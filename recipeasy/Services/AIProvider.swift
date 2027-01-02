//
//  AIProvider.swift
//  recipeasy
//
//  Protocol defining the interface for AI recipe generation providers
//

import Foundation

/// Errors that can occur during recipe generation
enum AIProviderError: LocalizedError {
    case invalidURL
    case invalidResponse
    case networkError(Error)
    case decodingError(Error)
    case apiError(String)
    case invalidAPIKey
    case quotaExceeded
    case serverError
    case unsupportedOnDevice
    case unsupportedLanguage
    case subscriptionProofInvalid
    case subscriptionInactive
    case rateLimited
    case requestRejected
    case requestTooLarge

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL configuration"
        case .invalidResponse:
            return "Invalid response from AI service"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .decodingError(let error):
            return "Failed to process recipe: \(error.localizedDescription)"
        case .apiError(let message):
            return message
        case .invalidAPIKey:
            return "That API key didn't work. Check Settings."
        case .quotaExceeded:
            return "OpenAI quota is used up. Try later."
        case .serverError:
            return "AI service error. Try again later."
        case .unsupportedOnDevice:
            return "Apple Intelligence isn't available. Choose OpenAI in Settings."
        case .unsupportedLanguage:
            return "Apple Intelligence doesn't support this language."
        case .subscriptionProofInvalid:
            return "Couldn't verify your subscription. Restore purchases and try again."
        case .subscriptionInactive:
            return "Your subscription isn't active. Subscribe or add an API key."
        case .rateLimited:
            return "Too many requests. Try again later."
        case .requestRejected:
            return "Couldn't send that recipe request. Try again."
        case .requestTooLarge:
            return "That request is too long. Shorten it and try again."
        }
    }
}

/// Protocol for AI recipe generation providers
protocol AIProvider {
    /// The display name of the provider (e.g., "OpenAI", "Apple Intelligence")
    var name: String { get }

    /// Whether this provider is available on the current device
    var isAvailable: Bool { get }

    /// Generate a recipe from a text prompt
    /// - Parameter prompt: The user's recipe request
    /// - Returns: A generated Recipe object
    /// - Throws: AIProviderError if generation fails
    func generateRecipe(prompt: String) async throws -> Recipe
}

/// Enum to identify different AI providers
enum AIProviderType: String, Codable, CaseIterable {
    case openai = "OpenAI"
    case appleIntelligence = "Apple Intelligence"

    var displayName: String {
        self.rawValue
    }

    var description: String {
        switch self {
        case .openai:
            return "Needs an API key or a subscription"
        case .appleIntelligence:
            return "Runs on this iPhone. No API key."
        }
    }
}
