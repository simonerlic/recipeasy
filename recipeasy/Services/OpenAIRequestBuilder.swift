//
//  OpenAIRequestBuilder.swift
//  recipeasy
//
//  Builds Chat Completions requests. Endpoint and auth header stay
//  injectable so a later backend proxy can replace the OpenAI URL/key.
//

import Foundation

struct OpenAIConfiguration {
    var endpoint: URL
    var model: String
    var reasoningEffort: String
    var temperature: Double

    static let `default` = OpenAIConfiguration(
        endpoint: URL(string: "https://api.openai.com/v1/chat/completions")!,
        model: "gpt-6-luna",
        reasoningEffort: "none",
        temperature: 0.7
    )

    func authorizationHeader(for apiKey: String) -> (field: String, value: String) {
        ("Authorization", "Bearer \(apiKey)")
    }
}

enum OpenAIRequestBuilder {
    static let systemPrompt = """
    You are a helpful cooking assistant. Generate detailed recipes with exact measurements, step-by-step instructions, difficulty ratings, and cooking tips.
    Follow the schema exactly and provide all required fields.
    Ensure all measurements are precise with numeric values.
    Keep step descriptions clear and concise.
    Include relevant cooking tips in the notes field.
    Ensure you set the difficulty level accordingly, with "Easy" being quick and beginner friendly, "Medium" being achievable for a home chef, and "Hard" being fairly difficult or lengthy for the average person.
    """

    static var recipeJSONSchema: [String: Any] {
        [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "name": ["type": "string"],
                "description": ["type": "string"],
                "cookingTimeMinutes": ["type": "integer", "minimum": 1],
                "difficulty": ["type": "string", "enum": ["Easy", "Medium", "Hard"]],
                "ingredients": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "properties": [
                            "name": ["type": "string"],
                            "amount": ["type": "number", "minimum": 0],
                            "unit": ["type": "string"],
                            "notes": ["type": ["string", "null"]]
                        ],
                        "required": ["name", "amount", "unit", "notes"]
                    ]
                ],
                "steps": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "additionalProperties": false,
                        "properties": [
                            "orderIndex": ["type": "integer", "minimum": 0],
                            "description": ["type": "string"],
                            "durationMinutes": ["type": ["integer", "null"]],
                            "notes": ["type": ["string", "null"]]
                        ],
                        "required": ["orderIndex", "description", "durationMinutes", "notes"]
                    ]
                ],
                "notes": ["type": "string"]
            ],
            "required": ["name", "description", "cookingTimeMinutes", "difficulty", "ingredients", "steps", "notes"]
        ]
    }

    static func requestBody(
        prompt: String,
        configuration: OpenAIConfiguration = .default
    ) -> [String: Any] {
        [
            "model": configuration.model,
            "reasoning_effort": configuration.reasoningEffort,
            "temperature": configuration.temperature,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": prompt]
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "recipe_response",
                    "strict": true,
                    "schema": recipeJSONSchema
                ]
            ]
        ]
    }

    static func makeRequest(
        prompt: String,
        apiKey: String,
        configuration: OpenAIConfiguration = .default
    ) throws -> URLRequest {
        var request = URLRequest(url: configuration.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let auth = configuration.authorizationHeader(for: apiKey)
        request.setValue(auth.value, forHTTPHeaderField: auth.field)
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody(prompt: prompt, configuration: configuration))
        return request
    }
}

enum ImportPrompt {
    static let recipeJSONExample = """
        {
            "name": "Recipe name",
            "description": "Brief description",
            "cookingTimeMinutes": 30,
            "difficulty": "Easy",
            "ingredients": [
                {
                    "name": "Ingredient name",
                    "amount": 2.0,
                    "unit": "cups",
                    "notes": null
                }
            ],
            "steps": [
                {
                    "orderIndex": 0,
                    "description": "Step description",
                    "durationMinutes": 5,
                    "notes": null
                }
            ],
            "notes": "Additional tips and notes"
        }
        """
}
