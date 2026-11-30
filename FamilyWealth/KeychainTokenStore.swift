import Foundation
import Security

protocol TokenStoring {
    func read() -> Result<String?, Error>
    func save(_ token: String) throws
    func delete() throws
}

struct KeychainError: Error, LocalizedError {
    let status: OSStatus

    var errorDescription: String? {
        "钥匙串读写失败（\(status)）"
    }
}

struct KeychainTokenStore: TokenStoring {
    var service = "com.huayanpei.familywealth.session"
    var account = "bearer"

    func read() -> Result<String?, Error> {
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query(returningData: true) as CFDictionary, &item)
        if status == errSecItemNotFound {
            return .success(nil)
        }
        guard status == errSecSuccess,
              let data = item as? Data,
              let token = String(data: data, encoding: .utf8),
              !token.isEmpty
        else {
            return .failure(KeychainError(status: status))
        }
        return .success(token)
    }

    func save(_ token: String) throws {
        SecItemDelete(query(returningData: false) as CFDictionary)
        var add = query(returningData: false)
        add[kSecValueData as String] = Data(token.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError(status: status)
        }
    }

    func delete() throws {
        let status = SecItemDelete(query(returningData: false) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }

    private func query(returningData: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if returningData {
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
        }
        return query
    }
}
