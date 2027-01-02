//
//  SampleRecipeSeeder.swift
//  recipeasy
//
//  Inserts a sample recipe when launched with -SeedSampleRecipes so the
//  servings scaler can be demonstrated on a simulator.
//

import Foundation
import SwiftData

enum SampleRecipeSeeder {
    static let launchArgument = "-SeedSampleRecipes"
    static let sampleName = "Lemon Herb Chicken"

    @MainActor
    static func seedIfNeeded(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains(launchArgument) else { return }

        let descriptor = FetchDescriptor<Recipe>()
        let existing = (try? context.fetch(descriptor)) ?? []
        if existing.contains(where: { $0.name == sampleName && $0.ingredients.count >= 6 }) {
            return
        }

        for recipe in existing where recipe.name == sampleName {
            context.delete(recipe)
        }

        let recipe = Recipe(
            name: sampleName,
            recipeDescription: "Weeknight chicken with lemon, garlic, and herbs. Scale the servings to match whoever is at the table.",
            cookingTimeMinutes: 30,
            difficulty: .easy,
            notes: "Salt is listed as to taste, so it stays the same when you change servings.",
            servings: 4
        )
        context.insert(recipe)

        let ingredients = [
            Ingredient(name: "chicken thighs", amount: 1.5, unit: "lb", notes: "boneless"),
            Ingredient(name: "olive oil", amount: 2, unit: "tbsp"),
            Ingredient(name: "garlic", amount: 3, unit: "cloves", notes: "minced"),
            Ingredient(name: "lemon juice", amount: 0.25, unit: "cup"),
            Ingredient(name: "chicken broth", amount: 0.5, unit: "cup"),
            Ingredient(name: "dried oregano", amount: 1, unit: "tsp"),
            Ingredient(name: "salt", amount: 0, unit: "", notes: "to taste")
        ]
        for ingredient in ingredients {
            ingredient.recipe = recipe
            context.insert(ingredient)
        }
        recipe.ingredients = ingredients

        let steps = [
            CookingStep(orderIndex: 0, stepDescription: "Pat the chicken dry and season with salt.", durationMinutes: 5),
            CookingStep(orderIndex: 1, stepDescription: "Sear the chicken in olive oil until golden.", durationMinutes: 8),
            CookingStep(orderIndex: 2, stepDescription: "Add garlic, lemon juice, broth, and oregano. Simmer until cooked through.", durationMinutes: 15)
        ]
        for step in steps {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = steps

        try? context.save()
    }
}
