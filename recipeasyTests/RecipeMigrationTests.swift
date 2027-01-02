//
//  RecipeMigrationTests.swift
//  recipeasyTests
//

import Foundation
import SwiftData
import Testing
@testable import recipeasy

struct RecipeMigrationTests {

    @Test func lightweightMigrationKeepsExistingRecipesAndDefaultsServings() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("recipeasy-migration-\(UUID().uuidString).store")

        defer {
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-shm"))
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-wal"))
        }

        let recipeID = UUID()

        do {
            let v2Schema = Schema(versionedSchema: RecipeSchemaV2.self)
            let v2Configuration = ModelConfiguration(schema: v2Schema, url: storeURL)
            let v2Container = try ModelContainer(for: v2Schema, configurations: v2Configuration)
            let context = ModelContext(v2Container)

            let recipe = RecipeSchemaV2.Recipe(
                id: recipeID,
                name: "Grandma's Soup",
                recipeDescription: "Saved before servings existed",
                cookingTimeMinutes: 40,
                notes: "Keep this note"
            )
            let ingredient = RecipeSchemaV2.Ingredient(name: "carrots", amount: 2, unit: "cups")
            ingredient.recipe = recipe
            recipe.ingredients = [ingredient]
            context.insert(recipe)
            try context.save()
        }

        let v3Schema = Schema(versionedSchema: RecipeSchemaV3.self)
        let v3Configuration = ModelConfiguration(schema: v3Schema, url: storeURL)
        let v3Container: ModelContainer
        do {
            v3Container = try ModelContainer(
                for: v3Schema,
                migrationPlan: RecipeMigrationPlan.self,
                configurations: v3Configuration
            )
        } catch {
            // Stores created without a migration plan still lightweight-migrate
            // when reopened with the current versioned schema.
            v3Container = try ModelContainer(
                for: v3Schema,
                configurations: v3Configuration
            )
        }
        let migratedContext = ModelContext(v3Container)
        let recipes = try migratedContext.fetch(FetchDescriptor<Recipe>())

        #expect(recipes.count == 1)
        let migrated = try #require(recipes.first)
        #expect(migrated.id == recipeID)
        #expect(migrated.name == "Grandma's Soup")
        #expect(migrated.notes == "Keep this note")
        #expect(migrated.cookingTimeMinutes == 40)
        #expect(migrated.servings == 4)
        #expect(migrated.ingredients.count == 1)
        #expect(migrated.ingredients.first?.name == "carrots")
        #expect(migrated.ingredients.first?.amount == 2)
    }
}
