import Foundation
import Security

final class KeychainStore {
    static let shared = KeychainStore()
    private let service = "cn.yuangelaoge.interview-copilot.secrets"

    private init() {}

    func get(_ key: SecretKey) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return ""
        }
        return string
    }

    func set(_ value: String, for key: SecretKey) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            delete(key)
            return
        }

        guard let data = trimmed.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    func delete(_ key: SecretKey) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        SecItemDelete(query as CFDictionary)
    }

    func loadSnapshot() -> SecretSnapshot {
        SecretSnapshot(
            volcengineApiKey: get(.volcengineApiKey),
            volcengineAppKey: get(.volcengineAppKey),
            volcengineAccessKey: get(.volcengineAccessKey),
            aliyunApiKey: get(.aliyunApiKey),
            openAIAsrApiKey: get(.openAIAsrApiKey),
            fastModelApiKey: get(.fastModelApiKey),
            deepModelApiKey: get(.deepModelApiKey),
            visionModelApiKey: get(.visionModelApiKey)
        )
    }

    func saveSnapshot(_ snapshot: SecretSnapshot) {
        set(snapshot.volcengineApiKey, for: .volcengineApiKey)
        set(snapshot.volcengineAppKey, for: .volcengineAppKey)
        set(snapshot.volcengineAccessKey, for: .volcengineAccessKey)
        set(snapshot.aliyunApiKey, for: .aliyunApiKey)
        set(snapshot.openAIAsrApiKey, for: .openAIAsrApiKey)
        set(snapshot.fastModelApiKey, for: .fastModelApiKey)
        set(snapshot.deepModelApiKey, for: .deepModelApiKey)
        set(snapshot.visionModelApiKey, for: .visionModelApiKey)
    }
}
