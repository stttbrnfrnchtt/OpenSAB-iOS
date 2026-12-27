import Foundation

public enum SecuritySessionError: Error, LocalizedError, Equatable {
    case noStoredKey
    case secureExchangeFailed(String)
    case checksumMismatch(expected: UInt16, actual: UInt16)
    case keyValidationFailed(String, rejected: Bool)

    public var errorDescription: String? {
        switch self {
        case .noStoredKey:
            return "BTU is already secured but no stored AES session key was found"
        case .secureExchangeFailed(let msg):
            return "RSA-1024 secure exchange failed: \(msg)"
        case .checksumMismatch(let expected, let actual):
            return String(format: "AES key CRC-16 mismatch: expected=0x%04X actual=0x%04X", expected, actual)
        case .keyValidationFailed(let msg, _):
            return "AES key validation failed: \(msg)"
        }
    }
}

public struct SecuritySession: Equatable, Sendable {
    public let deviceId: String
    public let aesKey: Data
    public let incrementId: Int32

    public init(deviceId: String, aesKey: Data, incrementId: Int32) {
        self.deviceId = deviceId
        self.aesKey = aesKey
        self.incrementId = incrementId
    }
}

/// Implements the Honda BTU RSA-1024 -> AES-128-ECB security handshake and key validation.
public final class SecuritySessionManager {
    private static let cmdSecureExchange: UInt8 = 0x02
    private static let cmdValidation: UInt8 = 0x03
    private static let securedStatus = Data([0x01])
    private static let rsaBlockBytes = 128
    private static let exchangeReadAttempts = 3
    private static let exchangeReadSpacingNs: UInt64 = 75_000_000

    private let keyStore: SessionKeyStore

    public init(keyStore: SessionKeyStore) {
        self.keyStore = keyStore
    }

    public func establishSession(deviceId: String, transport: GattTransport) async throws -> SecuritySession {
        try await establish(deviceId: deviceId, transport: transport, mayRecover: true)
    }

    private func establish(
        deviceId: String,
        transport: GattTransport,
        mayRecover: Bool
    ) async throws -> SecuritySession {
        let status = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceSecurity,
            characteristicUuid: SabGattUuids.charSecurityStatus
        )

        // Exact [0x01] means secured; [0x01, 0x00] or anything else is not secured.
        let isAlreadySecured = (status == Self.securedStatus)
        let aesKey: Data
        if isAlreadySecured {
            guard let persisted = keyStore.getSessionKey(for: deviceId) else {
                throw SecuritySessionError.noStoredKey
            }
            aesKey = persisted
        } else {
            aesKey = try await performSecureExchange(transport: transport)
        }

        let incrementId: Int32
        do {
            incrementId = try await validateWithOneRetry(transport: transport, aesKey: aesKey)
        } catch let error as SecuritySessionError {
            if case .keyValidationFailed = error, mayRecover {
                keyStore.removeSessionKey(for: deviceId)
                return try await establish(deviceId: deviceId, transport: transport, mayRecover: false)
            }
            throw error
        }

        keyStore.saveSessionKey(aesKey, for: deviceId)
        return SecuritySession(deviceId: deviceId, aesKey: aesKey, incrementId: incrementId)
    }

    private func performSecureExchange(transport: GattTransport) async throws -> Data {
        let keyPair = try SabCrypto.generateRsaKeyPair(keySize: SabCrypto.rsaKeySizeBits)
        let modulus = try SabCrypto.extractModulus(from: keyPair.publicKey)

        var exchangePayload = Data([Self.cmdSecureExchange])
        exchangePayload.append(modulus)

        try await transport.writeCharacteristic(
            serviceUuid: SabGattUuids.serviceSecurity,
            characteristicUuid: SabGattUuids.charSecurityControlPoint,
            payload: exchangePayload,
            withResponse: true
        )

        let dataSourcePayload = try await readSecureExchangeAnswer(transport: transport)
        if dataSourcePayload.count == 1 {
            throw SecuritySessionError.secureExchangeFailed(
                String(format: "BTU refused exchange with error byte 0x%02X", dataSourcePayload[0])
            )
        }
        guard dataSourcePayload.count == Self.rsaBlockBytes else {
            throw SecuritySessionError.secureExchangeFailed(
                "Expected 128 bytes from DataSource, got \(dataSourcePayload.count)"
            )
        }

        let decrypted = try SabCrypto.rsaDecrypt(privateKey: keyPair.privateKey, ciphertext: dataSourcePayload)
        guard decrypted.count >= 128 else {
            throw SecuritySessionError.secureExchangeFailed("Decrypted RSA block too short (\(decrypted.count))")
        }

        let aesKey = decrypted.subdata(in: 110..<126)
        let receivedCrcData = decrypted.subdata(in: 126..<128)
        let computedCrcData = Crc16Arc.calculateLe(aesKey)

        if receivedCrcData != computedCrcData {
            let expected = UInt16(receivedCrcData[0]) | (UInt16(receivedCrcData[1]) << 8)
            let actual = UInt16(computedCrcData[0]) | (UInt16(computedCrcData[1]) << 8)
            throw SecuritySessionError.checksumMismatch(expected: expected, actual: actual)
        }

        return aesKey
    }

    private func readSecureExchangeAnswer(transport: GattTransport) async throws -> Data {
        var answer = Data()
        for attempt in 0..<Self.exchangeReadAttempts {
            if attempt > 0 {
                try await Task.sleep(nanoseconds: Self.exchangeReadSpacingNs)
            }
            answer = try await transport.readCharacteristic(
                serviceUuid: SabGattUuids.serviceSecurity,
                characteristicUuid: SabGattUuids.charSecurityDataSource
            )
            if answer.count == 1 || answer.count == Self.rsaBlockBytes {
                return answer
            }
        }
        return answer
    }

    private func validateWithOneRetry(transport: GattTransport, aesKey: Data) async throws -> Int32 {
        do {
            return try await validateKeyWithBtu(transport: transport, aesKey: aesKey)
        } catch SecuritySessionError.keyValidationFailed(_, let rejected) where !rejected {
            return try await validateKeyWithBtu(transport: transport, aesKey: aesKey)
        }
    }

    private func validateKeyWithBtu(transport: GattTransport, aesKey: Data) async throws -> Int32 {
        var cmd = Data([Self.cmdValidation])
        cmd.append(Crc16Arc.calculateLe(cmd))
        let encryptedCmd = try SabCrypto.aesEncryptPkcs7(key: aesKey, plaintext: cmd)

        // LE Int16(1) prefix + 16-byte encrypted command = 18 bytes
        var writePayload = Data([0x01, 0x00])
        writePayload.append(encryptedCmd)

        try await transport.writeCharacteristic(
            serviceUuid: SabGattUuids.serviceSecurity,
            characteristicUuid: SabGattUuids.charSecurityControlPoint,
            payload: writePayload,
            withResponse: true
        )

        let resp = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceSecurity,
            characteristicUuid: SabGattUuids.charSecurityDataSource
        )
        guard resp.count > 2 else {
            throw SecuritySessionError.keyValidationFailed("Validation response too short (\(resp.count))", rejected: false)
        }

        let ciphertext = resp.subdata(in: 2..<resp.count)
        let decrypted: Data
        do {
            decrypted = try SabCrypto.aesDecryptLenient(key: aesKey, ciphertext: ciphertext)
        } catch {
            throw SecuritySessionError.keyValidationFailed("Validation payload decrypt error", rejected: false)
        }

        guard decrypted.count >= 5 else {
            throw SecuritySessionError.keyValidationFailed("Decrypted validation payload too short (\(decrypted.count))", rejected: false)
        }

        let status = decrypted[0]
        guard status == 1 else {
            throw SecuritySessionError.keyValidationFailed("BTU rejected validation with status \(status)", rejected: true)
        }

        let inc = UInt32(decrypted[1])
            | (UInt32(decrypted[2]) << 8)
            | (UInt32(decrypted[3]) << 16)
            | (UInt32(decrypted[4]) << 24)
        return Int32(bitPattern: inc)
    }
}
