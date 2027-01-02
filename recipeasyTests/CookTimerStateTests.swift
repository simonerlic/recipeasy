//
//  CookTimerStateTests.swift
//  recipeasyTests
//

import Foundation
import Testing
@testable import recipeasy

@MainActor
struct CookTimerStateTests {
    @Test func runningTimerCountsDownFromItsFireDate() {
        let start = Date(timeIntervalSince1970: 1_000)
        let remaining = CookTimerClock.remainingSeconds(
            fireDate: start.addingTimeInterval(90),
            pausedRemaining: 90,
            phase: .running,
            now: start.addingTimeInterval(30)
        )
        #expect(remaining == 60)
    }

    @Test func pausedTimerKeepsItsRemainingTime() {
        let remaining = CookTimerClock.remainingSeconds(
            fireDate: nil,
            pausedRemaining: 42,
            phase: .paused,
            now: Date()
        )
        #expect(remaining == 42)
    }

    @Test func refreshMarksATimerDoneAndKeepsOthersRunning() {
        let store = CookTimerStore(restoreSavedTimers: false)
        let start = Date(timeIntervalSince1970: 5_000)
        store.replaceTimersForTesting([
            CookTimerRecord(
                id: UUID(),
                sourceKey: "sear",
                label: "Sear",
                phrase: "3 minutes per side",
                totalSeconds: 10,
                remainingSeconds: 10,
                phase: .running,
                fireDate: start.addingTimeInterval(10),
                usesAlarmKit: false
            ),
            CookTimerRecord(
                id: UUID(),
                sourceKey: "sauce",
                label: "Sauce",
                phrase: "simmer for 10 minutes",
                totalSeconds: 600,
                remainingSeconds: 600,
                phase: .running,
                fireDate: start.addingTimeInterval(600),
                usesAlarmKit: false
            )
        ])

        store.refresh(now: start.addingTimeInterval(10))

        #expect(store.timers.first { $0.sourceKey == "sear" }?.phase == .done)
        #expect(store.timers.first { $0.sourceKey == "sauce" }?.phase == .running)
        #expect(store.timers.first { $0.sourceKey == "sauce" }?.remainingSeconds == 590)
        #expect(store.finishedLabel == "Sear")
        #expect(store.phrasePhase(for: "sear") == .done)
        #expect(store.phrasePhase(for: "sauce") == .running)
    }

    @Test func pauseAndCancelUpdateTimerState() {
        let store = CookTimerStore(restoreSavedTimers: false)
        let start = Date(timeIntervalSince1970: 8_000)
        let id = UUID()
        store.replaceTimersForTesting([
            CookTimerRecord(
                id: id,
                sourceKey: "rest",
                label: "Rest",
                phrase: "rest for 1 hour",
                totalSeconds: 120,
                remainingSeconds: 120,
                phase: .running,
                fireDate: start.addingTimeInterval(120),
                usesAlarmKit: false
            )
        ])

        store.pause(id: id, now: start.addingTimeInterval(20))
        #expect(store.timers[0].phase == .paused)
        #expect(store.timers[0].remainingSeconds == 100)

        store.resume(id: id, now: start.addingTimeInterval(50))
        #expect(store.timers[0].phase == .running)
        store.refresh(now: start.addingTimeInterval(80))
        #expect(store.timers[0].remainingSeconds == 70)

        store.cancel(id: id)
        #expect(store.timers.isEmpty)
        #expect(store.phrasePhase(for: "rest") == nil)
    }

    @Test func clockFormatsMinutesAndHours() {
        #expect(CookTimerClock.formatted(75) == "1:15")
        #expect(CookTimerClock.formatted(3661) == "1:01:01")
    }
}
