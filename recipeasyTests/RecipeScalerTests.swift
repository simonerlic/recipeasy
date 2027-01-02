//
//  RecipeScalerTests.swift
//  recipeasyTests
//

import Testing
@testable import recipeasy

struct RecipeScalerTests {

    @Test func scaleFactorDoublesWhenServingsDouble() {
        #expect(RecipeScaler.scaleFactor(baseServings: 4, targetServings: 8) == 2)
    }

    @Test func scaleFactorHalvesWhenServingsHalve() {
        #expect(RecipeScaler.scaleFactor(baseServings: 4, targetServings: 2) == 0.5)
    }

    @Test func scaleFactorTreatsInvalidBaseAsOne() {
        #expect(RecipeScaler.scaleFactor(baseServings: 0, targetServings: 3) == 3)
    }

    @Test func scaledAmountMultipliesNumericQuantities() {
        #expect(RecipeScaler.scaledAmount(1.5, factor: 2) == 3)
        #expect(RecipeScaler.scaledAmount(2, baseServings: 4, targetServings: 6) == 3)
    }

    @Test func nonNumericAmountsAreLeftAlone() {
        #expect(RecipeScaler.isScalable(amount: 0) == false)
        #expect(RecipeScaler.scaledAmount(0, factor: 3) == 0)
        #expect(RecipeScaler.scaledAmount(-1, factor: 2) == -1)
        #expect(RecipeScaler.displayAmount(0, unit: "", baseServings: 4, targetServings: 8) == "0")
    }

    @Test func cupAmountsUseCookingFractions() {
        #expect(RecipeScaler.formatAmount(0.5, unit: "cup") == "1/2")
        #expect(RecipeScaler.formatAmount(0.25, unit: "cups") == "1/4")
        #expect(RecipeScaler.formatAmount(1.5, unit: "tbsp") == "1 1/2")
        #expect(RecipeScaler.formatAmount(0.333, unit: "cup") == "3/8")
    }

    @Test func scaledCupsRoundToFriendlyFractions() {
        let scaled = RecipeScaler.scaledAmount(1, baseServings: 4, targetServings: 6)
        #expect(scaled == 1.5)
        #expect(RecipeScaler.formatAmount(scaled, unit: "cup") == "1 1/2")
    }

    @Test func metricAmountsRoundToKitchenFriendlyValues() {
        #expect(RecipeScaler.formatAmount(12.4, unit: "g") == "12")
        #expect(RecipeScaler.formatAmount(2.26, unit: "ml") == "2.3")
        #expect(RecipeScaler.formatAmount(250, unit: "ml") == "250")
    }

    @Test func countUnitsRoundToHalves() {
        #expect(RecipeScaler.formatAmount(1.4, unit: "cloves") == "1.5")
        #expect(RecipeScaler.formatAmount(2.0, unit: "") == "2")
    }

    @Test func servingsAreClampedToSupportedRange() {
        #expect(RecipeScaler.clampedServings(0) == 1)
        #expect(RecipeScaler.clampedServings(100) == 48)
        #expect(RecipeScaler.clampedServings(6) == 6)
    }
}
