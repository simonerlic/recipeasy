//
//  SampleRecipeSeeder.swift
//  recipeasy
//
//  Inserts a sample recipe when launched with -SeedSampleRecipes so cook
//  mode can be demonstrated on a simulator.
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
        if existing.contains(where: { $0.name == "Lemon Herb Chicken" && $0.steps.count >= 3 }) {
            return
        }

        for recipe in existing where recipe.name == "Lemon Herb Chicken" {
            context.delete(recipe)
        }

        let recipe = Recipe(
            name: "Lemon Herb Chicken",
            recipeDescription: "Weeknight chicken with lemon, garlic, and herbs.",
            cookingTimeMinutes: 30,
            difficulty: .easy,
            notes: "Keep the pan hot so the chicken browns before simmering."
        )
        context.insert(recipe)

        let ingredients = [
            Ingredient(name: "chicken thighs", amount: 1.5, unit: "lb", notes: "boneless"),
            Ingredient(name: "olive oil", amount: 2, unit: "tbsp"),
            Ingredient(name: "garlic", amount: 3, unit: "cloves", notes: "minced")
        ]
        for ingredient in ingredients {
            ingredient.recipe = recipe
            context.insert(ingredient)
        }
        recipe.ingredients = ingredients

        let steps = [
            CookingStep(orderIndex: 0, stepDescription: "Pat the chicken dry and season both sides with salt and pepper.", durationMinutes: 5, notes: "Dry chicken browns better."),
            CookingStep(orderIndex: 1, stepDescription: "Sear the chicken in olive oil until golden.", durationMinutes: 8),
            CookingStep(orderIndex: 2, stepDescription: "Add garlic, lemon juice, and broth. Simmer until the chicken is cooked through.", durationMinutes: 15)
        ]
        for step in steps {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = steps
        try? context.save()
    }
}
