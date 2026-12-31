//
//  RecipeJSONParser.swift
//  recipeasy
//

import Foundation

enum RecipeJSONParser {
    static func parse(_ json: String) throws -> Recipe {
        let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let jsonData = trimmed.data(using: .utf8), !trimmed.isEmpty else {
            throw AIProviderError.decodingError(
                NSError(domain: "RecipeJSONParser", code: -1, userInfo: [
                    NSLocalizedDescriptionKey: "Recipe JSON was empty"
                ])
            )
        }

        do {
            let recipeData = try JSONDecoder().decode(AIRecipeData.self, from: jsonData)
            return try recipe(from: recipeData)
        } catch let error as AIProviderError {
            throw error
        } catch {
            throw AIProviderError.decodingError(error)
        }
    }

    static func recipe(from recipeData: AIRecipeData) throws -> Recipe {
        let ingredients = recipeData.ingredients.map { ingredient in
            Ingredient(
                name: ingredient.name,
                amount: ingredient.amount,
                unit: ingredient.unit,
                notes: ingredient.notes
            )
        }

        let steps = recipeData.steps.map { step in
            CookingStep(
                orderIndex: step.orderIndex,
                stepDescription: step.description,
                durationMinutes: step.durationMinutes,
                notes: step.notes
            )
        }

        guard let difficulty = difficultyLevel(from: recipeData.difficulty) else {
            throw AIProviderError.decodingError(
                NSError(domain: "RecipeJSONParser", code: -1, userInfo: [
                    NSLocalizedDescriptionKey: "Invalid difficulty level"
                ])
            )
        }

        return Recipe(
            name: recipeData.name,
            recipeDescription: recipeData.description,
            ingredients: ingredients,
            steps: steps,
            cookingTimeMinutes: recipeData.cookingTimeMinutes,
            difficulty: difficulty,
            notes: recipeData.notes,
            isAIGenerated: true
        )
    }

    static func difficultyLevel(from rawValue: String) -> DifficultyLevel? {
        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "easy":
            return .easy
        case "medium":
            return .medium
        case "hard":
            return .hard
        default:
            return DifficultyLevel(rawValue: rawValue)
        }
    }
}
