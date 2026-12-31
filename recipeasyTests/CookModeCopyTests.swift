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
}
