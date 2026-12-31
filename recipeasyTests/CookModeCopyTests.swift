//
//  CookModeCopyTests.swift
//  recipeasyTests
//

import Foundation
import Testing
@testable import recipeasy

struct CookModeCopyTests {
    @Test func progressLabelUsesOneBasedSteps() {
        #expect(CookModeCopy.progressLabel(stepIndex: 0, totalSteps: 3) == "Step 1 of 3")
        #expect(CookModeCopy.progressLabel(stepIndex: 2, totalSteps: 3) == "Step 3 of 3")
    }

    @Test func encouragementChangesAcrossTheRecipe() {
        #expect(CookModeCopy.encouragement(stepIndex: 0, totalSteps: 3).contains("Apron"))
        #expect(CookModeCopy.encouragement(stepIndex: 1, totalSteps: 3).contains("Halfway"))
        #expect(CookModeCopy.encouragement(stepIndex: 2, totalSteps: 3).contains("Last step"))
    }

    @Test func timerProgressFillsAsTimePasses() {
        let timer = CookTimerController()
        timer.prepare(stepID: UUID(), durationMinutes: 1, recipeName: "Soup", stepDescription: "Simmer")
        #expect(timer.progress == 0)
        timer.remainingSeconds = 30
        #expect(timer.progress == 0.5)
        timer.remainingSeconds = 0
        #expect(timer.progress == 1)
    }
}
