//
//  APIAccess.swift
//  recipeasy
//
//  Shared subscriber-key lookup and OpenAI key selection.
//

import Foundation

enum APIEnv {
    enum Keys {
        static let apiKey = "OPENAI_API_KEY"
    }

    static let apiKey: String = {
        guard let dict = Bundle.main.infoDictionary,
              let apiKeyString = dict[Keys.apiKey] as? String else {
            return ""
        }
        if apiKeyString.hasPrefix("$(") {
            return ""
        }
        return apiKeyString
    }()
}

enum APIAccess {
    static func subscriberAPIKey() -> String {
        APIEnv.apiKey
    }

    /// Picks the OpenAI key used for generation and import.
    /// Subscribers use the embedded subscriber key. Everyone else uses the BYOK key.
    static func activeAPIKey(
        isSubscribed: Bool,
        userAPIKey: String,
        subscriberAPIKey: String = APIEnv.apiKey
    ) -> String {
        if isSubscribed {
            return subscriberAPIKey
        }
        return userAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func needsOpenAISetup(
        provider: AIProviderType,
        isSubscribed: Bool,
        userAPIKey: String
    ) -> Bool {
        guard provider == .openai else { return false }
        if isSubscribed {
            return subscriberAPIKey().isEmpty
        }
        return userAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
