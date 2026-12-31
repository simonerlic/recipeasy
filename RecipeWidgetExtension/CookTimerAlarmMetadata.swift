//
//  CookTimerAlarmMetadata.swift
//  RecipeWidgetExtension
//
//  Must match the app target's AlarmKit metadata.
//

import AlarmKit
import Foundation

nonisolated struct CookTimerAlarmMetadata: AlarmMetadata {
    var recipeName: String
    var stepSummary: String
}
