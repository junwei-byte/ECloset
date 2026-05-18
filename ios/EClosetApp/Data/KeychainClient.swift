import Foundation
import Security

struct KeychainClient {
    var readRefreshToken: () -> String?
    var saveRefreshToken: (String) throws -> Void
    var deleteRefreshToken: () throws -> Void

    static let live = KeychainClient(
        readRefreshToken: {
            var query = baseQuery
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne

            var item: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &item)
            guard status == errSecSuccess, let data = item as? Data else {
                return nil
            }
            return String(data: data, encoding: .utf8)
        },
        saveRefreshToken: { token in
            let deleteStatus = SecItemDelete(baseQuery as CFDictionary)
            guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
                throw KeychainError.unhandledStatus(deleteStatus)
            }
            var query = baseQuery
            query[kSecValueData as String] = Data(token.utf8)
            let status = SecItemAdd(query as CFDictionary, nil)
            guard status == errSecSuccess else {
                throw KeychainError.unhandledStatus(status)
            }
        },
        deleteRefreshToken: {
            let status = SecItemDelete(baseQuery as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainError.unhandledStatus(status)
            }
        }
    )

    static let inMemory: KeychainClient = {
        final class Box {
            var token: String?
        }
        let box = Box()
        return KeychainClient(
            readRefreshToken: { box.token },
            saveRefreshToken: { box.token = $0 },
            deleteRefreshToken: { box.token = nil }
        )
    }()
}

private let baseQuery: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.ecloset.session",
    kSecAttrAccount as String: "refresh-token"
]

enum KeychainError: Error {
    case unhandledStatus(OSStatus)
}
