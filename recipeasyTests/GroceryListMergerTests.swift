//
//  GroceryListMergerTests.swift
//  recipeasyTests
//

import Testing
@testable import recipeasy

struct GroceryListMergerTests {

    @Test func combinesMatchingIngredientsWhenUnitsMatch() {
        let items = GroceryListMerger.merge([
            GroceryIngredientInput(name: "Olive Oil", amount: 2, unit: "tbsp", notes: nil, recipeName: "Chicken"),
            GroceryIngredientInput(name: "olive oil", amount: 1, unit: "tablespoons", notes: nil, recipeName: "Rice")
        ])

        #expect(items.count == 1)
        #expect(items[0].amount == 3)
        #expect(items[0].recipeNames == ["Chicken", "Rice"])
    }

    @Test func keepsIngredientsSeparateWhenUnitsDiffer() {
        let items = GroceryListMerger.merge([
            GroceryIngredientInput(name: "milk", amount: 1, unit: "cup", notes: nil, recipeName: "Pancakes"),
            GroceryIngredientInput(name: "milk", amount: 200, unit: "ml", notes: nil, recipeName: "Sauce")
        ])

        #expect(items.count == 2)
        #expect(items.map(\.unit) == ["cup", "ml"])
    }

    @Test func doesNotCombineDifferentIngredientNames() {
        let items = GroceryListMerger.merge([
            GroceryIngredientInput(name: "brown sugar", amount: 1, unit: "cup", notes: nil, recipeName: "Cookies"),
            GroceryIngredientInput(name: "sugar", amount: 1, unit: "cup", notes: nil, recipeName: "Cake")
        ])

        #expect(items.count == 2)
    }

    @Test func leavesNonNumericAmountsUncombinedButKeepsTheItem() {
        let items = GroceryListMerger.merge([
            GroceryIngredientInput(name: "salt", amount: 0, unit: "", notes: "to taste", recipeName: "Chicken"),
            GroceryIngredientInput(name: "salt", amount: 0, unit: "", notes: "to taste", recipeName: "Rice")
        ])

        #expect(items.count == 1)
        #expect(items[0].amount == 0)
        #expect(items[0].notes == ["to taste"])
        #expect(items[0].recipeNames == ["Chicken", "Rice"])
    }

    @Test func preservesCheckedStateWhenRebuilding() {
        let previous = [
            GroceryListItem(name: "olive oil", amount: 2, unit: "tbsp", isChecked: true)
        ]
        let rebuilt = GroceryListMerger.mergePreservingChecks(
            [
                GroceryIngredientInput(name: "olive oil", amount: 2, unit: "tbsp", notes: nil, recipeName: "Chicken"),
                GroceryIngredientInput(name: "olive oil", amount: 1, unit: "tbsp", notes: nil, recipeName: "Rice")
            ],
            previousItems: previous
        )

        #expect(rebuilt.count == 1)
        #expect(rebuilt[0].amount == 3)
        #expect(rebuilt[0].isChecked)
        #expect(rebuilt[0].id == previous[0].id)
    }

    @Test func exportTextIncludesCheckboxesAndQuantities() {
        let text = GroceryListMerger.exportText(
            items: [
                GroceryListItem(name: "olive oil", amount: 3, unit: "tbsp", isChecked: false),
                GroceryListItem(name: "salt", amount: 0, unit: "", notes: ["to taste"], isChecked: true)
            ],
            recipeNames: ["Lemon Herb Chicken", "Garlic Butter Rice"]
        )

        #expect(text.contains("From: Lemon Herb Chicken, Garlic Butter Rice"))
        #expect(text.contains("[ ] 3 tbsp olive oil"))
        #expect(text.contains("[x] salt (to taste)"))
    }
}
