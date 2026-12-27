import Foundation
import OpenSABCore
import Security

public final class KeychainSessionStore: SessionKeyStore, @unchecked Sendable {
    private let service = "com.opensab.ios.sessionkeys"

    public init() {}

    public func getSessionKey(for deviceId: String) -> Data? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: deviceId,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else { return nil }
        return item as? Data
    }

    public func saveSessionKey(_ key: Data, for deviceId: String) {
        removeSessionKey(for: deviceId)
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: deviceId,
            kSecValueData: key,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    public func removeSessionKey(for deviceId: String) {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: deviceId
        ]
        SecItemDelete(query as CFDictionary)
    }
}
