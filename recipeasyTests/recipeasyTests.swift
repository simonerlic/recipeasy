//
//  recipeasyTests.swift
//  recipeasyTests
//
//  Created by Simon Erlic on 2024-11-16.
//

import Testing
@testable import recipeasy

struct recipeasyTests {

    @Test func example() async throws {
        #expect(GroceryListMerger.normalizeUnit("Tablespoons") == "tbsp")
    }

}
