//
//  CookDurationParserTests.swift
//  recipeasyTests
//

import Foundation
import Testing
@testable import recipeasy

struct CookDurationParserTests {
    @Test func parsesMinuteHourAndSecondPhrases() {
        let simmer = CookDurationParser.matches(in: "Simmer for 10 minutes.")
        #expect(simmer.count == 1)
        #expect(simmer[0].phrase.lowercased() == "simmer for 10 minutes")
        #expect(simmer[0].defaultSeconds == 10 * 60)

        let rest = CookDurationParser.matches(in: "Rest for 1 hour before slicing.")
        #expect(rest[0].defaultSeconds == 3600)
        #expect(rest[0].phrase.lowercased().contains("1 hour"))

        let sear = CookDurationParser.matches(in: "Sear 3 minutes per side.")
        #expect(sear[0].defaultSeconds == 3 * 60)
        #expect(sear[0].isPerSide)
        #expect(sear[0].phrase.lowercased().contains("per side"))

        let seconds = CookDurationParser.matches(in: "Toast the spices for 45 seconds.")
        #expect(seconds[0].defaultSeconds == 45)
    }

    @Test func rangeDefaultsToTheUpperBound() {
        let bake = CookDurationParser.matches(in: "Bake 25-30 min until golden.")
        #expect(bake.count == 1)
        #expect(bake[0].lowerSeconds == 25 * 60)
        #expect(bake[0].defaultSeconds == 30 * 60)
        #expect(bake[0].phrase.lowercased().contains("25-30 min"))

        let words = CookDurationParser.matches(in: "Cook 8 to 10 minutes.")
        #expect(words[0].defaultSeconds == 10 * 60)

        let dual = CookDurationParser.matches(in: "Roast 1 hour to 1 hour 15 minutes.")
        #expect(dual[0].defaultSeconds == 75 * 60)
    }

    @Test func parsesApproximateAndVaguePhrasing() {
        let about = CookDurationParser.matches(in: "Simmer about 5 minutes.")
        #expect(about[0].defaultSeconds == 5 * 60)
        #expect(about[0].isApproximate)

        let few = CookDurationParser.matches(in: "Cook a few minutes until fragrant.")
        #expect(few[0].lowerSeconds == 3 * 60)
        #expect(few[0].defaultSeconds == 5 * 60)
        #expect(few[0].isApproximate)

        let half = CookDurationParser.matches(in: "Chill for half an hour.")
        #expect(half[0].defaultSeconds == 30 * 60)

        let combined = CookDurationParser.matches(in: "Bake 1 hour 30 minutes.")
        #expect(combined[0].defaultSeconds == 90 * 60)
    }

    @Test func ignoresTextWithoutACookTime() {
        #expect(CookDurationParser.matches(in: "Pat the chicken dry and season both sides with salt and pepper.").isEmpty)
        #expect(CookDurationParser.matches(in: "Heat the oven to 350 degrees.").isEmpty)
        #expect(CookDurationParser.matches(in: "Add 2 tablespoons of olive oil.").isEmpty)
    }

    @Test func findsMoreThanOnePhraseInAStep() {
        let matches = CookDurationParser.matches(
            in: "Sear 3 minutes per side, then simmer for 10 minutes."
        )
        #expect(matches.count == 2)
        #expect(matches[0].isPerSide)
        #expect(matches[1].defaultSeconds == 10 * 60)
    }

    @Test func fallsBackToDurationMinutesOnlyWhenTextHasNoPhrase() {
        let fallback = CookDurationParser.timers(
            stepDescription: "Simmer until the chicken is cooked through.",
            notes: nil,
            durationMinutes: 15
        )
        #expect(fallback.description.isEmpty)
        #expect(fallback.fallback?.defaultSeconds == 15 * 60)
        #expect(fallback.fallback?.isFallback == true)

        let phraseWins = CookDurationParser.timers(
            stepDescription: "Simmer for 12 minutes.",
            notes: nil,
            durationMinutes: 15
        )
        #expect(phraseWins.fallback == nil)
        #expect(phraseWins.description[0].defaultSeconds == 12 * 60)

        let none = CookDurationParser.timers(
            stepDescription: "Season both sides.",
            notes: nil,
            durationMinutes: nil
        )
        #expect(none.fallback == nil)
        #expect(none.description.isEmpty)
    }
}
