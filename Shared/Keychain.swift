import Foundation
import Security

/* 令牌不进 UserDefaults。UserDefaults 是明文 plist，备份、越狱设备、共享容器
   都能直接读到；家庭密钥派生的 token 等同于全家数据的钥匙，必须放钥匙串。
   这里只做最小封装，一个账号一条记录，退出登录时整条删除。 */
struct Keychain {
    private static let service = "cn.ruantrix.xiaogongfen.session"

    static func save(_ value: String, account: String) -> Bool {
        let data = Data(value.utf8)
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func read(account: String) -> String? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        query[kSecReturnAttributes as String] = false
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// 会话凭据的完整快照，钥匙串里逐字段存，读的时候拼回来。
struct StoredSession: Codable, Equatable {
    let token: String
    let familyId: String
    let familyName: String
    let role: String
    let savedAt: Int64
}

enum SessionVault {
    private static let account = "primary"

    static func save(_ session: StoredSession) {
        guard let data = try? JSONEncoder().encode(session),
              let text = String(data: data, encoding: .utf8) else { return }
        _ = Keychain.save(text, account: account)
    }

    static func load() -> StoredSession? {
        guard let text = Keychain.read(account: account),
              let data = text.data(using: .utf8),
              let session = try? JSONDecoder().decode(StoredSession.self, from: data) else { return nil }
        return session
    }

    static func clear() {
        Keychain.delete(account: account)
    }
}
