import CommonCrypto
import Foundation
import Security

public enum SabCryptoError: Error, LocalizedError, Equatable {
    case keyGenerationFailed(String)
    case publicKeyExportFailed(String)
    case invalidDerFormat(String)
    case invalidModulusLength(Int)
    case rsaOperationFailed(String)
    case invalidAesKeyLength(Int)
    case aesOperationFailed(Int32)

    public var errorDescription: String? {
        switch self {
        case .keyGenerationFailed(let msg): return "RSA key generation failed: \(msg)"
        case .publicKeyExportFailed(let msg): return "RSA public key export failed: \(msg)"
        case .invalidDerFormat(let msg): return "Invalid PKCS#1 DER public key: \(msg)"
        case .invalidModulusLength(let len): return "Expected 128-byte RSA modulus, got \(len)"
        case .rsaOperationFailed(let msg): return "RSA operation failed: \(msg)"
        case .invalidAesKeyLength(let len): return "AES key must be 16 bytes, got \(len)"
        case .aesOperationFailed(let status): return "AES CommonCrypto error: \(status)"
        }
    }
}

public struct SabRsaKeyPair {
    public let privateKey: SecKey
    public let publicKey: SecKey

    public init(privateKey: SecKey, publicKey: SecKey) {
        self.privateKey = privateKey
        self.publicKey = publicKey
    }
}

/// Primitives of the BTU session handshake (RSA-1024 raw + AES-128-ECB).
public enum SabCrypto {
    public static let rsaKeySizeBits = 1024

    public static func generateRsaKeyPair(keySize: Int = rsaKeySizeBits) throws -> SabRsaKeyPair {
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits: keySize
        ]
        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            let msg = error?.takeRetainedValue().localizedDescription ?? "unknown"
            throw SabCryptoError.keyGenerationFailed(msg)
        }
        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            throw SabCryptoError.keyGenerationFailed("SecKeyCopyPublicKey returned nil")
        }
        return SabRsaKeyPair(privateKey: privateKey, publicKey: publicKey)
    }

    /// Extracts the 128-byte big-endian RSA modulus from a PKCS#1 DER public key,
    /// stripping any single leading 0x00 sign byte.
    public static func extractModulus(from publicKey: SecKey) throws -> Data {
        var error: Unmanaged<CFError>?
        guard let external = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
            let msg = error?.takeRetainedValue().localizedDescription ?? "unknown"
            throw SabCryptoError.publicKeyExportFailed(msg)
        }

        var cursor = 0
        func readLength() throws -> Int {
            guard cursor < external.count else {
                throw SabCryptoError.invalidDerFormat("Unexpected end of DER length")
            }
            let first = external[cursor]
            cursor += 1
            if first < 0x80 {
                return Int(first)
            }
            let byteCount = Int(first & 0x7F)
            guard byteCount > 0, byteCount <= 4, cursor + byteCount <= external.count else {
                throw SabCryptoError.invalidDerFormat("Invalid DER long length")
            }
            var len = 0
            for _ in 0..<byteCount {
                len = (len << 8) | Int(external[cursor])
                cursor += 1
            }
            return len
        }

        // Expect SEQUENCE (0x30)
        guard cursor < external.count, external[cursor] == 0x30 else {
            throw SabCryptoError.invalidDerFormat("Missing SEQUENCE tag")
        }
        cursor += 1
        _ = try readLength()

        // Expect INTEGER (0x02) for modulus
        guard cursor < external.count, external[cursor] == 0x02 else {
            throw SabCryptoError.invalidDerFormat("Missing modulus INTEGER tag")
        }
        cursor += 1
        let modulusLength = try readLength()
        guard cursor + modulusLength <= external.count else {
            throw SabCryptoError.invalidDerFormat("Modulus truncated")
        }

        var modulus = external.subdata(in: cursor..<(cursor + modulusLength))
        if modulus.first == 0x00 {
            modulus = modulus.dropFirst()
        }
        guard modulus.count == 128 else {
            throw SabCryptoError.invalidModulusLength(modulus.count)
        }
        return Data(modulus)
    }

    public static func rsaEncrypt(publicKey: SecKey, plaintext: Data) throws -> Data {
        var error: Unmanaged<CFError>?
        guard let result = SecKeyCreateEncryptedData(
            publicKey,
            .rsaEncryptionRaw,
            plaintext as CFData,
            &error
        ) as Data? else {
            let msg = error?.takeRetainedValue().localizedDescription ?? "unknown"
            throw SabCryptoError.rsaOperationFailed(msg)
        }
        return result
    }

    public static func rsaDecrypt(privateKey: SecKey, ciphertext: Data) throws -> Data {
        var error: Unmanaged<CFError>?
        guard let result = SecKeyCreateDecryptedData(
            privateKey,
            .rsaEncryptionRaw,
            ciphertext as CFData,
            &error
        ) as Data? else {
            let msg = error?.takeRetainedValue().localizedDescription ?? "unknown"
            throw SabCryptoError.rsaOperationFailed(msg)
        }
        return result
    }

    public static func aesEncryptPkcs7(key: Data, plaintext: Data) throws -> Data {
        try cryptAesEcb(key: key, input: plaintext, operation: CCOperation(kCCEncrypt), pkcs7: true)
    }

    /// Tries PKCS7 padding first and falls back to NoPadding only when padding validation fails.
    public static func aesDecryptLenient(key: Data, ciphertext: Data) throws -> Data {
        do {
            return try cryptAesEcb(key: key, input: ciphertext, operation: CCOperation(kCCDecrypt), pkcs7: true)
        } catch SabCryptoError.aesOperationFailed(let status) where status == Int32(kCCDecodeError) {
            return try cryptAesEcb(key: key, input: ciphertext, operation: CCOperation(kCCDecrypt), pkcs7: false)
        }
    }

    private static func cryptAesEcb(
        key: Data,
        input: Data,
        operation: CCOperation,
        pkcs7: Bool
    ) throws -> Data {
        guard key.count == kCCKeySizeAES128 else {
            throw SabCryptoError.invalidAesKeyLength(key.count)
        }

        let options: CCOptions = pkcs7
            ? CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding)
            : CCOptions(kCCOptionECBMode)

        let outCapacity = input.count + kCCBlockSizeAES128
        var outBytes = [UInt8](repeating: 0, count: outCapacity)
        var outLength: size_t = 0

        let status = key.withUnsafeBytes { keyPtr in
            input.withUnsafeBytes { inPtr in
                CCCrypt(
                    operation,
                    CCAlgorithm(kCCAlgorithmAES),
                    options,
                    keyPtr.baseAddress,
                    kCCKeySizeAES128,
                    nil,
                    inPtr.baseAddress,
                    input.count,
                    &outBytes,
                    outCapacity,
                    &outLength
                )
            }
        }

        guard status == kCCSuccess else {
            throw SabCryptoError.aesOperationFailed(status)
        }
        return Data(outBytes.prefix(outLength))
    }
}
