//
//  SampleRecipeSeeder.swift
//  recipeasy
//
//  Inserts sample recipes when launched with -SeedSampleRecipes so the
//  grocery list can be demonstrated on a simulator.
//

import Foundation
import SwiftData

enum SampleRecipeSeeder {
    static let launchArgument = "-SeedSampleRecipes"

    @MainActor
    static func seedIfNeeded(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains(launchArgument) else { return }

        let descriptor = FetchDescriptor<Recipe>()
        let existing = (try? context.fetch(descriptor)) ?? []
        if existing.contains(where: { $0.name == "Lemon Herb Chicken" })
            && existing.contains(where: { $0.name == "Garlic Butter Rice" }) {
            return
        }

        if !existing.contains(where: { $0.name == "Lemon Herb Chicken" }) {
            insert(
                name: "Lemon Herb Chicken",
                description: "Weeknight chicken with lemon, garlic, and herbs.",
                ingredients: [
                    Ingredient(name: "chicken thighs", amount: 1.5, unit: "lb", notes: "boneless"),
                    Ingredient(name: "olive oil", amount: 2, unit: "tbsp"),
                    Ingredient(name: "garlic", amount: 3, unit: "cloves", notes: "minced"),
                    Ingredient(name: "lemon juice", amount: 0.25, unit: "cup"),
                    Ingredient(name: "salt", amount: 0, unit: "", notes: "to taste")
                ],
                steps: [
                    CookingStep(orderIndex: 0, stepDescription: "Sear the chicken in olive oil.", durationMinutes: 8)
                ],
                cookingTimeMinutes: 30,
                in: context
            )
        }

        if !existing.contains(where: { $0.name == "Garlic Butter Rice" }) {
            insert(
                name: "Garlic Butter Rice",
                description: "Fluffy rice with garlic, butter, and olive oil.",
                ingredients: [
                    Ingredient(name: "rice", amount: 1, unit: "cup"),
                    Ingredient(name: "olive oil", amount: 1, unit: "tbsp"),
                    Ingredient(name: "garlic", amount: 2, unit: "cloves", notes: "sliced"),
                    Ingredient(name: "butter", amount: 1, unit: "tbsp"),
                    Ingredient(name: "salt", amount: 0, unit: "", notes: "to taste")
                ],
                steps: [
                    CookingStep(orderIndex: 0, stepDescription: "Simmer rice until tender.", durationMinutes: 18)
                ],
                cookingTimeMinutes: 20,
                in: context
            )
        }
    }

    @MainActor
    private static func insert(
        name: String,
        description: String,
        ingredients: [Ingredient],
        steps: [CookingStep],
        cookingTimeMinutes: Int,
        in context: ModelContext
    ) {
        let recipe = Recipe(
            name: name,
            recipeDescription: description,
            cookingTimeMinutes: cookingTimeMinutes,
            difficulty: .easy
        )
        context.insert(recipe)
        for ingredient in ingredients {
            ingredient.recipe = recipe
            context.insert(ingredient)
        }
        recipe.ingredients = ingredients
        for step in steps {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = steps
        try? context.save()
    }
}
