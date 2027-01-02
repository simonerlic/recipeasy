//
//  APIAccess.swift
//  recipeasy
//
//  Routes OpenAI calls for subscribers and BYOK users.
//

import Foundation

enum OpenAIAuth: Equatable {
    case apiKey(String)
    case subscriberProof(String)

    var isAvailable: Bool {
        switch self {
        case .apiKey(let key):
            return !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .subscriberProof(let proof):
            return !proof.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var usesProxy: Bool {
        if case .subscriberProof = self {
            return true
        }
        return false
    }
}

enum APIAccess {
    static let proxyEndpoint = URL(string: "https://recipeasy-proxy.simonerlic.workers.dev/v1/chat/completions")!
    static let transactionHeader = "X-Recipeasy-Transaction"
    static let subscriptionProductID = "dev.serlic.recipeasypro"

    /// Subscribers go through the proxy. Everyone else uses the BYOK key.
    static func auth(
        isSubscribed: Bool,
        userAPIKey: String,
        transactionProof: String?
    ) -> OpenAIAuth {
        if isSubscribed {
            return .subscriberProof(transactionProof ?? "")
        }
        return .apiKey(userAPIKey.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func needsOpenAISetup(
        provider: AIProviderType,
        isSubscribed: Bool,
        userAPIKey: String
    ) -> Bool {
        guard provider == .openai else { return false }
        if isSubscribed {
            return false
        }
        return userAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func makeOpenAIProvider(
        isSubscribed: Bool,
        userAPIKey: String,
        transactionProof: String?,
        session: URLSession = .shared
    ) -> OpenAIProvider {
        OpenAIProvider(
            auth: auth(
                isSubscribed: isSubscribed,
                userAPIKey: userAPIKey,
                transactionProof: transactionProof
            ),
            session: session
        )
    }
}
