//
//  CookTimerAlarmMetadata.swift
//  recipeasy
//
//  Shared with the widget extension so AlarmKit can present cooking timers.
//

import AlarmKit
import Foundation

nonisolated struct CookTimerAlarmMetadata: AlarmMetadata {
    var recipeName: String
    var stepSummary: String
}
