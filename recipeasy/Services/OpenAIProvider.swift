//
//  OpenAIProvider.swift
//  recipeasy
//
//  OpenAI implementation of the AIProvider protocol
//

import Foundation

class OpenAIProvider: AIProvider {
    private let auth: OpenAIAuth
    private let session: URLSession
    private let configuration: OpenAIConfiguration
    private let maxRetries: Int
    private let retryDelayNanoseconds: UInt64

    var name: String {
        "OpenAI"
    }

    var isAvailable: Bool {
        auth.isAvailable
    }

    convenience init(
        apiKey: String,
        session: URLSession = .shared,
        configuration: OpenAIConfiguration = .default,
        maxRetries: Int = 3,
        retryDelayNanoseconds: UInt64 = 1_000_000_000
    ) {
        self.init(
            auth: .apiKey(apiKey),
            session: session,
            configuration: configuration,
            maxRetries: maxRetries,
            retryDelayNanoseconds: retryDelayNanoseconds
        )
    }

    init(
        auth: OpenAIAuth,
        session: URLSession = .shared,
        configuration: OpenAIConfiguration? = nil,
        maxRetries: Int = 3,
        retryDelayNanoseconds: UInt64 = 1_000_000_000
    ) {
        self.auth = auth
        self.session = session
        self.configuration = configuration ?? (auth.usesProxy ? .subscriberProxy : .default)
        self.maxRetries = maxRetries
        self.retryDelayNanoseconds = retryDelayNanoseconds
    }

    func generateRecipe(prompt: String) async throws -> Recipe {
        guard auth.isAvailable else {
            throw unavailableError
        }

        var lastError: Error?

        for attempt in 1...maxRetries {
            do {
                return try await generateRecipeAttempt(prompt: prompt)
            } catch let error as AIProviderError {
                lastError = error
                if shouldRetry(error), attempt < maxRetries {
                    try await sleepBeforeRetry(attempt: attempt)
                    continue
                }
                throw error
            } catch {
                lastError = error
                if attempt < maxRetries {
                    try await sleepBeforeRetry(attempt: attempt)
                    continue
                }
            }
        }

        throw lastError ?? AIProviderError.invalidResponse
    }

    private var unavailableError: AIProviderError {
        if auth.usesProxy {
            return .subscriptionProofInvalid
        }
        return .invalidAPIKey
    }

    private func shouldRetry(_ error: AIProviderError) -> Bool {
        switch error {
        case .quotaExceeded, .serverError, .networkError, .invalidResponse, .decodingError:
            return true
        case .invalidAPIKey, .apiError, .invalidURL, .unsupportedOnDevice, .unsupportedLanguage,
             .subscriptionProofInvalid, .subscriptionInactive, .rateLimited, .requestRejected, .requestTooLarge:
            return false
        }
    }

    private func sleepBeforeRetry(attempt: Int) async throws {
        guard retryDelayNanoseconds > 0 else { return }
        let multiplier = UInt64(1 << (attempt - 1))
        try await Task.sleep(nanoseconds: retryDelayNanoseconds * multiplier)
    }

    private func generateRecipeAttempt(prompt: String) async throws -> Recipe {
        guard auth.isAvailable else {
            throw unavailableError
        }

        let request: URLRequest
        do {
            request = try OpenAIRequestBuilder.makeRequest(
                prompt: prompt,
                auth: auth,
                configuration: configuration
            )
        } catch {
            throw AIProviderError.networkError(error)
        }

        do {
            let (data, response) = try await session.data(for: request)

            if let httpResponse = response as? HTTPURLResponse {
                try OpenAIResponseMapper.validate(
                    statusCode: httpResponse.statusCode,
                    data: data,
                    usesProxy: auth.usesProxy
                )
            }

            let aiResponse = try JSONDecoder().decode(AIResponse.self, from: data)
            guard let recipeJSON = aiResponse.choices.first?.message.content else {
                throw AIProviderError.apiError("Couldn't make a recipe. Try again.")
            }

            return try RecipeJSONParser.parse(recipeJSON)
        } catch let urlError as URLError {
            throw AIProviderError.networkError(urlError)
        } catch let recipeError as AIProviderError {
            throw recipeError
        } catch {
            throw AIProviderError.networkError(error)
        }
    }
}

enum OpenAIResponseMapper {
    static func validate(statusCode: Int, data: Data, usesProxy: Bool = false) throws {
        switch statusCode {
        case 200...299:
            return
        case 400:
            if usesProxy {
                throw AIProviderError.requestRejected
            }
            throw APIErrorFromBody(data)
        case 401:
            throw usesProxy ? AIProviderError.subscriptionProofInvalid : AIProviderError.invalidAPIKey
        case 402:
            if usesProxy {
                throw AIProviderError.subscriptionInactive
            }
            throw APIErrorFromBody(data)
        case 413:
            if usesProxy {
                throw AIProviderError.requestTooLarge
            }
            throw APIErrorFromBody(data)
        case 429:
            throw usesProxy ? AIProviderError.rateLimited : AIProviderError.quotaExceeded
        case 500...599:
            throw AIProviderError.serverError
        default:
            throw APIErrorFromBody(data)
        }
    }

    private static func APIErrorFromBody(_ data: Data) -> AIProviderError {
        if let errorResponse = try? JSONDecoder().decode(OpenAIErrorResponse.self, from: data) {
            return .apiError(errorResponse.error.message)
        }
        return .invalidResponse
    }
}

private struct OpenAIErrorResponse: Codable {
    let error: OpenAIError

    struct OpenAIError: Codable {
        let message: String
        let type: String?
        let code: String?
    }
}
