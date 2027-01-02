//
//  OpenAIProvider.swift
//  recipeasy
//
//  OpenAI implementation of the AIProvider protocol
//

import Foundation

class OpenAIProvider: AIProvider {
    private let apiKey: String
    private let session: URLSession
    private let configuration: OpenAIConfiguration
    private let maxRetries: Int
    private let retryDelayNanoseconds: UInt64

    var name: String {
        "OpenAI"
    }

    var isAvailable: Bool {
        !apiKey.isEmpty
    }

    init(
        apiKey: String,
        session: URLSession = .shared,
        configuration: OpenAIConfiguration = .default,
        maxRetries: Int = 3,
        retryDelayNanoseconds: UInt64 = 1_000_000_000
    ) {
        self.apiKey = apiKey
        self.session = session
        self.configuration = configuration
        self.maxRetries = maxRetries
        self.retryDelayNanoseconds = retryDelayNanoseconds
    }

    func generateRecipe(prompt: String) async throws -> Recipe {
        guard !apiKey.isEmpty else {
            throw AIProviderError.invalidAPIKey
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

    private func shouldRetry(_ error: AIProviderError) -> Bool {
        switch error {
        case .quotaExceeded, .serverError, .networkError, .invalidResponse, .decodingError:
            return true
        case .invalidAPIKey, .apiError, .invalidURL, .unsupportedOnDevice, .unsupportedLanguage:
            return false
        }
    }

    private func sleepBeforeRetry(attempt: Int) async throws {
        guard retryDelayNanoseconds > 0 else { return }
        let multiplier = UInt64(1 << (attempt - 1))
        try await Task.sleep(nanoseconds: retryDelayNanoseconds * multiplier)
    }

    private func generateRecipeAttempt(prompt: String) async throws -> Recipe {
        guard !apiKey.isEmpty else {
            throw AIProviderError.invalidAPIKey
        }

        let request: URLRequest
        do {
            request = try OpenAIRequestBuilder.makeRequest(
                prompt: prompt,
                apiKey: apiKey,
                configuration: configuration
            )
        } catch {
            throw AIProviderError.networkError(error)
        }

        do {
            let (data, response) = try await session.data(for: request)

            if let httpResponse = response as? HTTPURLResponse {
                try OpenAIResponseMapper.validate(statusCode: httpResponse.statusCode, data: data)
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
    static func validate(statusCode: Int, data: Data) throws {
        switch statusCode {
        case 200...299:
            return
        case 401:
            throw AIProviderError.invalidAPIKey
        case 429:
            throw AIProviderError.quotaExceeded
        case 500...599:
            throw AIProviderError.serverError
        default:
            if let errorResponse = try? JSONDecoder().decode(OpenAIErrorResponse.self, from: data) {
                throw AIProviderError.apiError(errorResponse.error.message)
            }
            throw AIProviderError.invalidResponse
        }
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
