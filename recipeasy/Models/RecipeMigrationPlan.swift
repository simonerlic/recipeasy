//
//  RecipeMigrationPlan.swift
//  recipeasy
//
//  Handles schema migrations to preserve user data across app updates
//

import Foundation
import SwiftData

enum RecipeMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [RecipeSchemaV2.self, RecipeSchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [migrateV2toV3]
    }

    /// Adds `Recipe.servings` with a default of 4 so existing recipes keep
    /// their ingredients, steps, and history after the update.
    static let migrateV2toV3 = MigrationStage.lightweight(
        fromVersion: RecipeSchemaV2.self,
        toVersion: RecipeSchemaV3.self
    )
}
