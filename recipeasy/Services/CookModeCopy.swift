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

    static func encouragement(stepIndex: Int, totalSteps: Int) -> String {
        guard totalSteps > 0 else { return "Whenever you're ready." }
        if stepIndex <= 0 {
            return "Apron on. Let's make something good."
        }
        if stepIndex >= totalSteps - 1 {
            return "Last step. The kitchen smells like victory."
        }
        if stepIndex == totalSteps / 2 {
            return "Halfway there. Taste as you go."
        }
        return "Nice pace. Keep the pan happy."
    }

    static let completionTitle = "Dinner's ready"
    static let completionMessage = "You cooked the whole recipe. Time to eat."
}
