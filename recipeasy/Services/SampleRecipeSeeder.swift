//
//  SampleRecipeSeeder.swift
//  recipeasy
//
//  Inserts sample recipes when launched with -SeedSampleRecipes so the
//  servings scaler and grocery list can be demonstrated on a simulator.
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
        let chickenReady = existing.contains { $0.name == sampleName && $0.ingredients.count >= 6 }
        let riceReady = existing.contains { $0.name == "Garlic Butter Rice" }
        if chickenReady && riceReady {
            return
        }

        if !chickenReady {
            for recipe in existing where recipe.name == sampleName {
                context.delete(recipe)
            }
            insertChicken(in: context)
        }

        if !riceReady {
            insertRice(in: context)
        }

        try? context.save()
    }

    @MainActor
    private static func insertChicken(in context: ModelContext) {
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
        attach(ingredients: ingredients, to: recipe, in: context)

        let steps = [
            CookingStep(orderIndex: 0, stepDescription: "Pat the chicken dry and season with salt.", durationMinutes: 5),
            CookingStep(orderIndex: 1, stepDescription: "Sear the chicken in olive oil until golden.", durationMinutes: 8),
            CookingStep(orderIndex: 2, stepDescription: "Add garlic, lemon juice, broth, and oregano. Simmer until cooked through.", durationMinutes: 15)
        ]
        attach(steps: steps, to: recipe, in: context)
    }

    @MainActor
    private static func insertRice(in context: ModelContext) {
        let recipe = Recipe(
            name: "Garlic Butter Rice",
            recipeDescription: "Fluffy rice with garlic, butter, and olive oil.",
            cookingTimeMinutes: 20,
            difficulty: .easy,
            servings: 4
        )
        context.insert(recipe)

        let ingredients = [
            Ingredient(name: "rice", amount: 1, unit: "cup"),
            Ingredient(name: "olive oil", amount: 1, unit: "tbsp"),
            Ingredient(name: "garlic", amount: 2, unit: "cloves", notes: "sliced"),
            Ingredient(name: "butter", amount: 1, unit: "tbsp"),
            Ingredient(name: "salt", amount: 0, unit: "", notes: "to taste")
        ]
        attach(ingredients: ingredients, to: recipe, in: context)

        let steps = [
            CookingStep(orderIndex: 0, stepDescription: "Simmer rice until tender.", durationMinutes: 18)
        ]
        attach(steps: steps, to: recipe, in: context)
    }

    @MainActor
    private static func attach(ingredients: [Ingredient], to recipe: Recipe, in context: ModelContext) {
        for ingredient in ingredients {
            ingredient.recipe = recipe
            context.insert(ingredient)
        }
        recipe.ingredients = ingredients
    }

    @MainActor
    private static func attach(steps: [CookingStep], to recipe: Recipe, in context: ModelContext) {
        for step in steps {
            step.recipe = recipe
            context.insert(step)
        }
        recipe.steps = steps
    }
}
