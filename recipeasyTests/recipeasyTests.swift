//
//  recipeasyTests.swift
//  recipeasyTests
//

import Foundation
import Testing
@testable import recipeasy

struct RecipeJSONParserTests {
    @Test func parsesCompleteRecipeJSON() throws {
        let recipe = try RecipeJSONParser.parse(Self.validRecipeJSON)

        #expect(recipe.name == "Tomato Pasta")
        #expect(recipe.recipeDescription == "A quick pasta")
        #expect(recipe.cookingTimeMinutes == 25)
        #expect(recipe.difficulty == .easy)
        #expect(recipe.notes == "Salt the water")
        #expect(recipe.isAIGenerated)
        #expect(recipe.ingredients.count == 1)
        #expect(recipe.ingredients[0].name == "pasta")
        #expect(recipe.ingredients[0].amount == 200)
        #expect(recipe.ingredients[0].unit == "g")
        #expect(recipe.ingredients[0].notes == nil)
        #expect(recipe.steps.count == 1)
        #expect(recipe.steps[0].orderIndex == 0)
        #expect(recipe.steps[0].stepDescription == "Boil the pasta")
        #expect(recipe.steps[0].durationMinutes == 10)
        #expect(recipe.steps[0].notes == nil)
    }

    @Test func groceryUnitAliasesNormalize() {
        #expect(GroceryListMerger.normalizeUnit("Tablespoons") == "tbsp")
    }

    @Test func scalerIsAvailableToTheAppTarget() {
        #expect(RecipeScaler.defaultServings == 4)
    }

    @Test func parsesLowercaseDifficulty() throws {
        let json = Self.validRecipeJSON.replacingOccurrences(of: "\"Easy\"", with: "\"easy\"")
        let recipe = try RecipeJSONParser.parse(json)
        #expect(recipe.difficulty == .easy)
    }

    @Test func rejectsMalformedJSON() {
        #expect(throws: AIProviderError.self) {
            try RecipeJSONParser.parse("{not-json")
        }
    }

    @Test func rejectsPartialJSONMissingRequiredFields() {
        let partial = """
        {"name":"Soup","description":"Hot"}
        """
        #expect(throws: AIProviderError.self) {
            try RecipeJSONParser.parse(partial)
        }
    }

    @Test func rejectsInvalidDifficulty() {
        let json = Self.validRecipeJSON.replacingOccurrences(of: "\"Easy\"", with: "\"Impossible\"")
        #expect(throws: AIProviderError.self) {
            try RecipeJSONParser.parse(json)
        }
    }

    private static let validRecipeJSON = """
    {
      "name": "Tomato Pasta",
      "description": "A quick pasta",
      "cookingTimeMinutes": 25,
      "difficulty": "Easy",
      "ingredients": [
        {"name": "pasta", "amount": 200, "unit": "g", "notes": null}
      ],
      "steps": [
        {"orderIndex": 0, "description": "Boil the pasta", "durationMinutes": 10, "notes": null}
      ],
      "notes": "Salt the water"
    }
    """
}

struct OpenAIRequestBuilderTests {
    @Test func requestBodyUsesLunaAndNoReasoning() throws {
        let body = OpenAIRequestBuilder.requestBody(prompt: "pasta")

        #expect(body["model"] as? String == "gpt-6-luna")
        #expect(body["reasoning_effort"] as? String == "none")
        #expect(body["temperature"] as? Double == 0.7)

        let format = try #require(body["response_format"] as? [String: Any])
        #expect(format["type"] as? String == "json_schema")
        let schemaWrapper = try #require(format["json_schema"] as? [String: Any])
        #expect(schemaWrapper["strict"] as? Bool == true)

        let schema = try #require(schemaWrapper["schema"] as? [String: Any])
        #expect(schema["additionalProperties"] as? Bool == false)
        let required = try #require(schema["required"] as? [String])
        #expect(Set(required) == Set(["name", "description", "cookingTimeMinutes", "difficulty", "ingredients", "steps", "notes"]))

        let properties = try #require(schema["properties"] as? [String: Any])
        let ingredients = try #require(properties["ingredients"] as? [String: Any])
        let ingredientItems = try #require(ingredients["items"] as? [String: Any])
        #expect(ingredientItems["additionalProperties"] as? Bool == false)
        #expect(Set(try #require(ingredientItems["required"] as? [String])) == Set(["name", "amount", "unit", "notes"]))

        let steps = try #require(properties["steps"] as? [String: Any])
        let stepItems = try #require(steps["items"] as? [String: Any])
        #expect(stepItems["additionalProperties"] as? Bool == false)
        #expect(Set(try #require(stepItems["required"] as? [String])) == Set(["orderIndex", "description", "durationMinutes", "notes"]))
    }

    @Test func makeRequestUsesChatCompletionsAndBearerAuth() throws {
        let request = try OpenAIRequestBuilder.makeRequest(prompt: "soup", apiKey: "sk-test")
        #expect(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")

        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == "gpt-6-luna")
    }

    @Test func customEndpointAndHeaderStaySwappable() throws {
        var configuration = OpenAIConfiguration.default
        configuration.endpoint = URL(string: "https://proxy.example.test/v1/recipes")!
        let request = try OpenAIRequestBuilder.makeRequest(
            prompt: "salad",
            apiKey: "proxy-token",
            configuration: configuration
        )
        #expect(request.url?.absoluteString == "https://proxy.example.test/v1/recipes")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer proxy-token")
    }

    @Test func subscriberRequestUsesProxyAndTransactionHeader() throws {
        let request = try OpenAIRequestBuilder.makeRequest(
            prompt: "soup",
            auth: .subscriberProof("header.payload.sig")
        )
        #expect(request.url?.absoluteString == "https://recipeasy-proxy.simonerlic.workers.dev/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "X-Recipeasy-Transaction") == "header.payload.sig")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }
}

struct RecipePreferencesTests {
    @Test func emptyPreferencesProduceEmptyPrefix() {
        let preferences = RecipePreferences()
        #expect(preferences.buildPromptPrefix() == "")
    }

    @Test func buildsPromptFromDietTimeAndCuisine() {
        let preferences = RecipePreferences(
            dietaryRestrictions: ["vegetarian", "glutenFree"],
            cookingTime: .quick,
            cuisine: .italian
        )
        let prefix = preferences.buildPromptPrefix()
        #expect(prefix.contains("Must be"))
        #expect(prefix.contains("Vegetarian") || prefix.contains("GlutenFree"))
        #expect(prefix.contains("less than 30 minutes"))
        #expect(prefix.contains("Italian cuisine"))
        #expect(prefix.hasSuffix(". "))
    }
}

struct APIAccessTests {
    @Test func subscribersUseProxyProof() {
        let auth = APIAccess.auth(
            isSubscribed: true,
            userAPIKey: "user-key",
            transactionProof: "storekit-jws"
        )
        #expect(auth == .subscriberProof("storekit-jws"))
    }

    @Test func byokUsersUseTheirOwnKey() {
        let auth = APIAccess.auth(
            isSubscribed: false,
            userAPIKey: "  user-key  ",
            transactionProof: "storekit-jws"
        )
        #expect(auth == .apiKey("user-key"))
    }

    @Test func openAISetupRequiredWithoutSubscriptionOrKey() {
        #expect(APIAccess.needsOpenAISetup(provider: .openai, isSubscribed: false, userAPIKey: ""))
        #expect(!APIAccess.needsOpenAISetup(provider: .openai, isSubscribed: false, userAPIKey: "sk-user"))
        #expect(!APIAccess.needsOpenAISetup(provider: .openai, isSubscribed: true, userAPIKey: ""))
        #expect(!APIAccess.needsOpenAISetup(provider: .appleIntelligence, isSubscribed: false, userAPIKey: ""))
    }
}

struct OpenAIResponseMapperTests {
    @Test func mapsUnauthorizedQuotaAndServerErrors() {
        #expect(throws: AIProviderError.self) {
            try OpenAIResponseMapper.validate(statusCode: 401, data: Data())
        }
        do {
            try OpenAIResponseMapper.validate(statusCode: 401, data: Data())
        } catch let error as AIProviderError {
            guard case .invalidAPIKey = error else {
                Issue.record("Expected invalidAPIKey, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }

        do {
            try OpenAIResponseMapper.validate(statusCode: 429, data: Data())
        } catch let error as AIProviderError {
            guard case .quotaExceeded = error else {
                Issue.record("Expected quotaExceeded, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }

        do {
            try OpenAIResponseMapper.validate(statusCode: 503, data: Data())
        } catch let error as AIProviderError {
            guard case .serverError = error else {
                Issue.record("Expected serverError, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func mapsProxyErrorsToFriendlyCopy() {
        let cases: [(Int, AIProviderError)] = [
            (401, .subscriptionProofInvalid),
            (402, .subscriptionInactive),
            (429, .rateLimited),
            (400, .requestRejected),
            (413, .requestTooLarge)
        ]

        for (status, expected) in cases {
            do {
                try OpenAIResponseMapper.validate(statusCode: status, data: Data(), usesProxy: true)
                Issue.record("Expected proxy error for \(status)")
            } catch let error as AIProviderError {
                #expect(error.errorDescription == expected.errorDescription)
                #expect(!(error.errorDescription ?? "").contains("—"))
            } catch {
                Issue.record("Unexpected error \(error)")
            }
        }
    }
}

@Suite(.serialized)
struct OpenAIProviderNetworkTests {
    @Test func retries429ThenSucceeds() async throws {
        MockURLProtocol.reset()
        MockURLProtocol.handlers = [
            { _ in (429, Data()) },
            { _ in (200, Self.successPayload) }
        ]

        let recipe = try await Self.makeProvider().generateRecipe(prompt: "pasta")
        #expect(recipe.name == "Tomato Pasta")
        #expect(MockURLProtocol.requestCount == 2)
    }

    @Test func retries500ThenFailsAfterMaxAttempts() async {
        MockURLProtocol.reset()
        MockURLProtocol.handlers = [
            { _ in (500, Data()) },
            { _ in (502, Data()) },
            { _ in (503, Data()) }
        ]

        do {
            _ = try await Self.makeProvider().generateRecipe(prompt: "pasta")
            Issue.record("Expected server error")
        } catch let error as AIProviderError {
            guard case .serverError = error else {
                Issue.record("Expected serverError, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }
        #expect(MockURLProtocol.requestCount == 3)
    }

    @Test func doesNotRetryUnauthorized() async {
        MockURLProtocol.reset()
        MockURLProtocol.handlers = [
            { _ in (401, Data()) },
            { _ in (200, Self.successPayload) }
        ]

        do {
            _ = try await Self.makeProvider().generateRecipe(prompt: "pasta")
            Issue.record("Expected invalid API key")
        } catch let error as AIProviderError {
            guard case .invalidAPIKey = error else {
                Issue.record("Expected invalidAPIKey, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }
        #expect(MockURLProtocol.requestCount == 1)
    }

    @Test func subscriberCallsProxyWithTransactionHeader() async throws {
        MockURLProtocol.reset()
        MockURLProtocol.handlers = [
            { request in
                #expect(request.url?.absoluteString == "https://recipeasy-proxy.simonerlic.workers.dev/v1/chat/completions")
                #expect(request.value(forHTTPHeaderField: "X-Recipeasy-Transaction") == "storekit-jws")
                #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
                return (200, Self.successPayload)
            }
        ]

        let recipe = try await Self.makeSubscriberProvider().generateRecipe(prompt: "pasta")
        #expect(recipe.name == "Tomato Pasta")
        #expect(MockURLProtocol.requestCount == 1)
    }

    @Test func subscriberMapsProxyUnauthorizedWithoutRetry() async {
        MockURLProtocol.reset()
        MockURLProtocol.handlers = [
            { _ in (401, Data()) },
            { _ in (200, Self.successPayload) }
        ]

        do {
            _ = try await Self.makeSubscriberProvider().generateRecipe(prompt: "pasta")
            Issue.record("Expected subscription proof error")
        } catch let error as AIProviderError {
            guard case .subscriptionProofInvalid = error else {
                Issue.record("Expected subscriptionProofInvalid, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error \(error)")
        }
        #expect(MockURLProtocol.requestCount == 1)
    }

    private static func makeProvider() -> OpenAIProvider {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return OpenAIProvider(
            apiKey: "sk-test",
            session: session,
            retryDelayNanoseconds: 0
        )
    }

    private static func makeSubscriberProvider() -> OpenAIProvider {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return OpenAIProvider(
            auth: .subscriberProof("storekit-jws"),
            session: session,
            retryDelayNanoseconds: 0
        )
    }

    private static let successPayload: Data = {
        let recipe = """
        {"name":"Tomato Pasta","description":"A quick pasta","cookingTimeMinutes":25,"difficulty":"Easy","ingredients":[{"name":"pasta","amount":200,"unit":"g","notes":null}],"steps":[{"orderIndex":0,"description":"Boil the pasta","durationMinutes":10,"notes":null}],"notes":"Salt the water"}
        """
        let envelope: [String: Any] = [
            "choices": [
                ["message": ["content": recipe]]
            ]
        ]
        return try! JSONSerialization.data(withJSONObject: envelope)
    }()
}

final class MockURLProtocol: URLProtocol {
    static var handlers: [(URLRequest) -> (Int, Data)] = []
    static var requestCount = 0
    private static let lock = NSLock()

    static func reset() {
        lock.lock()
        handlers = []
        requestCount = 0
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        Self.requestCount += 1
        let index = min(Self.requestCount - 1, max(Self.handlers.count - 1, 0))
        let handler = Self.handlers.isEmpty ? nil : Self.handlers[index]
        Self.lock.unlock()

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        let (status, data) = handler(request)
        let response = HTTPURLResponse(
            url: request.url ?? URL(string: "https://api.openai.com/v1/chat/completions")!,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
