//
//  SampleRecipeSeeder.swift
//  recipeasy
//
//  Inserts sample recipes when launched with -SeedSampleRecipes so servings,
//  the grocery list, and cook mode can be demonstrated on a simulator.
//

import Foundation
import SwiftData

enum SampleRecipeSeeder {
    static let launchArgument = "-SeedSampleRecipes"
    static let sampleName = "Lemon Herb Chicken"
    private static var didSeed = false

    @MainActor
    static func seedIfNeeded(in context: ModelContext) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains(launchArgument) else { return }
        guard !didSeed else { return }
        didSeed = true

        let descriptor = FetchDescriptor<Recipe>()
        let existing = (try? context.fetch(descriptor)) ?? []
        let chicken = existing.first { $0.name == sampleName }
        let rice = existing.first { $0.name == "Garlic Butter Rice" }
        let chickenReady = chicken.map(isCompleteChicken) ?? false
        let riceReady = rice.map(isCompleteRice) ?? false

        if chickenReady && riceReady {
            if let chicken {
                refreshSampleSteps(on: chicken, in: context)
            }
            return
        }

        // A previous seed can leave sample ingredients or steps on the wrong recipe.
        // Replace only the sample recipes so a fresh launch stays consistent.
        for recipe in existing where recipe.name == sampleName || recipe.name == "Garlic Butter Rice" {
            context.delete(recipe)
        }
        insertChicken(in: context)
        insertRice(in: context)
        try? context.save()
        #endif
    }

    private static func isCompleteChicken(_ recipe: Recipe) -> Bool {
        let names = Set(recipe.ingredients.map(\.name))
        let steps = recipe.steps.map(\.stepDescription)
        return recipe.ingredients.count == 7
            && names.contains("chicken thighs")
            && names.contains("chicken broth")
            && !names.contains("rice")
            && steps == sampleSteps().map(\.stepDescription)
    }

    private static func isCompleteRice(_ recipe: Recipe) -> Bool {
        let names = Set(recipe.ingredients.map(\.name))
        return recipe.ingredients.count == 5
            && names.contains("rice")
            && names.contains("butter")
            && recipe.steps.count == 1
            && recipe.steps.first?.stepDescription == "Simmer rice until tender."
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
        attach(steps: sampleSteps(), to: recipe, in: context)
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

    private static func sampleSteps() -> [CookingStep] {
        [
            CookingStep(orderIndex: 0, stepDescription: "Pat the chicken dry and season both sides with salt and pepper.", notes: "Dry chicken browns better."),
            CookingStep(orderIndex: 1, stepDescription: "Sear the chicken in olive oil for 4 minutes per side until golden.", durationMinutes: 8),
            CookingStep(orderIndex: 2, stepDescription: "Add garlic, lemon juice, and broth. Simmer for 15 minutes until the chicken is cooked through.", durationMinutes: 15)
        ]
    }

    @MainActor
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
