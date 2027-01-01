//
//  KeychainAPIKeyStore.swift
//  recipeasy
//
//  Stores the user's OpenAI API key in the Keychain and migrates any
//  legacy UserDefaults copies into that store.
//

import Foundation
import Security

enum KeychainAPIKeyStore {
    static let service = "dev.serlic.recipeasy"
    static let account = "OPENAI_API_KEY"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return ""
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func save(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            delete()
            return
        }

        let data = Data(trimmed.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

@MainActor
final class UserAPIKeyStore: ObservableObject {
    static let shared = UserAPIKeyStore()

    @Published var apiKey: String {
        didSet {
            guard apiKey != oldValue else { return }
            KeychainAPIKeyStore.save(apiKey)
        }
    }

    init(migrateLegacyDefaults: Bool = true) {
        let shouldMigrate = migrateLegacyDefaults
            && !ProcessInfo.processInfo.arguments.contains("-UITestResetAPIKey")
        if shouldMigrate {
            Self.migrateLegacyDefaultsIfNeeded()
        }
        self.apiKey = KeychainAPIKeyStore.read()
    }

    var hasAPIKey: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func reload() {
        apiKey = KeychainAPIKeyStore.read()
    }

    nonisolated static func migrateLegacyDefaultsIfNeeded() {
        let existing = KeychainAPIKeyStore.read()
        if !existing.isEmpty {
            clearLegacyDefaults()
            return
        }

        let groupKey = SharedDefaults.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let standardKey = (UserDefaults.standard.string(forKey: SharedDefaults.apiKeyKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let legacy = !groupKey.isEmpty ? groupKey : standardKey
        if !legacy.isEmpty {
            KeychainAPIKeyStore.save(legacy)
        }
        clearLegacyDefaults()
    }

    static func resetForTesting() {
        KeychainAPIKeyStore.delete()
        clearLegacyDefaults()
        shared.apiKey = ""
    }

    nonisolated private static func clearLegacyDefaults() {
        SharedDefaults.apiKey = ""
        UserDefaults.standard.removeObject(forKey: SharedDefaults.apiKeyKey)
    }
}
