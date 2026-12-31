//
//  CookModeCopy.swift
//  recipeasy
//

import Foundation

enum CookModeCopy {
    static func progressLabel(stepIndex: Int, totalSteps: Int) -> String {
        let current = min(max(stepIndex + 1, 1), max(totalSteps, 1))
        return "Step \(current) of \(max(totalSteps, 1))"
    }

    static let completionTitle = "Dinner's ready"
    static let completionMessage = "You cooked the whole recipe. Time to eat."
}
