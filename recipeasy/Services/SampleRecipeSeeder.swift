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
        if let recipe = existing.first(where: { $0.name == "Lemon Herb Chicken" }) {
            refreshSampleSteps(on: recipe, in: context)
            return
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

        let steps = sampleSteps()
        for step in steps {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = steps
        try? context.save()
    }

    private static func sampleSteps() -> [CookingStep] {
        [
            CookingStep(orderIndex: 0, stepDescription: "Pat the chicken dry and season both sides with salt and pepper.", notes: "Dry chicken browns better."),
            CookingStep(orderIndex: 1, stepDescription: "Sear the chicken in olive oil for 4 minutes per side until golden.", durationMinutes: 8),
            CookingStep(orderIndex: 2, stepDescription: "Add garlic, lemon juice, and broth. Simmer for 15 minutes until the chicken is cooked through.", durationMinutes: 15)
        ]
    }

    private static func refreshSampleSteps(on recipe: Recipe, in context: ModelContext) {
        let desired = sampleSteps()
        let current = recipe.steps.sorted { $0.orderIndex < $1.orderIndex }
        guard current.map(\.stepDescription) != desired.map(\.stepDescription) else { return }

        for step in recipe.steps {
            context.delete(step)
        }
        for step in desired {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = desired
        try? context.save()
    }
}
