import Foundation
import os
import Security

/// Storage for sensitive values such as API credentials
protocol SecretStore {
    /// Returns the stored value, or nil if there is none or it can't be read
    func string(forKey key: String) -> String?

    /// Stores a value; an empty string removes it. Returns whether the store was updated.
    @discardableResult
    func set(_ value: String, forKey key: String) -> Bool
}

/// Stores secrets as generic passwords in the Keychain
struct KeychainSecretStore: SecretStore {
    let service: String

    init(service: String = "com.moritzwade.upthere") {
        self.service = service
    }

    func string(forKey key: String) -> String? {
        var query = baseQuery(forKey: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            if status != errSecItemNotFound {
                logFailure("read", key: key, status: status)
            }
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    func set(_ value: String, forKey key: String) -> Bool {
        let query = baseQuery(forKey: key)

        if value.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                logFailure("delete", key: key, status: status)
                return false
            }
            return true
        }

        let newData = [kSecValueData as String: Data(value.utf8)]
        var status = SecItemUpdate(query as CFDictionary, newData as CFDictionary)
        if status == errSecItemNotFound {
            var item = query.merging(newData) { _, new in new }
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            logFailure("write", key: key, status: status)
            return false
        }
        return true
    }

    private func baseQuery(forKey key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
    }

    private func logFailure(_ operation: String, key: String, status: OSStatus) {
        AppLogger.viewModel.error("Keychain \(operation, privacy: .public) failed for \(key, privacy: .public): status \(status, privacy: .public)")
    }
}

/// Keeps secrets in memory only; used while running tests
final class InMemorySecretStore: SecretStore {
    private var values: [String: String] = [:]

    func string(forKey key: String) -> String? {
        values[key]
    }

    @discardableResult
    func set(_ value: String, forKey key: String) -> Bool {
        values[key] = value.isEmpty ? nil : value
        return true
    }
}
