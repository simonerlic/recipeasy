//
//  CookTimerStore.swift
//  recipeasy
//
//  Tracks cooking timers in cook mode and schedules AlarmKit countdowns,
//  falling back to a local notification when alarms are declined.
//

import AlarmKit
import Foundation
import SwiftUI
import UserNotifications

enum CookTimerPhase: String, Codable, Equatable {
    case running
    case paused
    case done
}

struct CookTimerRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var sourceKey: String
    var label: String
    var phrase: String
    var totalSeconds: Int
    var remainingSeconds: Int
    var phase: CookTimerPhase
    var fireDate: Date?
    var usesAlarmKit: Bool

    var formattedRemaining: String {
        CookTimerClock.formatted(remainingSeconds)
    }
}

enum CookTimerClock {
    static func formatted(_ seconds: Int) -> String {
        let clamped = max(seconds, 0)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func remainingSeconds(fireDate: Date?, pausedRemaining: Int, phase: CookTimerPhase, now: Date) -> Int {
        switch phase {
        case .paused, .done:
            return max(pausedRemaining, 0)
        case .running:
            guard let fireDate else { return max(pausedRemaining, 0) }
            return max(Int(ceil(fireDate.timeIntervalSince(now))), 0)
        }
    }
}

@MainActor
@Observable
final class CookTimerStore {
    private(set) var timers: [CookTimerRecord] = []
    var finishedLabel: String?

    private let defaultsKey = "cookTimerRecords"
    private var ticker: Timer?

    init(restoreSavedTimers: Bool = true) {
        if restoreSavedTimers {
            restore()
            refresh(now: Date())
            startTickerIfNeeded()
        }
    }

    func timer(for sourceKey: String) -> CookTimerRecord? {
        timers.first { $0.sourceKey == sourceKey && $0.phase != .done }
            ?? timers.first { $0.sourceKey == sourceKey }
    }

    func phrasePhase(for sourceKey: String) -> CookTimerPhase? {
        timer(for: sourceKey)?.phase
    }

    @discardableResult
    func start(
        sourceKey: String,
        label: String,
        phrase: String,
        seconds: Int,
        recipeName: String,
        stepSummary: String,
        now: Date = Date()
    ) async -> CookTimerRecord {
        cancel(sourceKey: sourceKey, now: now)

        let duration = max(seconds, 1)
        let id = UUID()
        var record = CookTimerRecord(
            id: id,
            sourceKey: sourceKey,
            label: label,
            phrase: phrase,
            totalSeconds: duration,
            remainingSeconds: duration,
            phase: .running,
            fireDate: now.addingTimeInterval(TimeInterval(duration)),
            usesAlarmKit: false
        )

        let scheduled = await scheduleSystemTimer(
            id: id,
            seconds: duration,
            label: label,
            recipeName: recipeName,
            stepSummary: stepSummary
        )
        record.usesAlarmKit = scheduled
        if !scheduled {
            scheduleNotification(for: record)
        }

        timers.append(record)
        persist()
        startTickerIfNeeded()
        return record
    }

    func pause(id: UUID, now: Date = Date()) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        refresh(now: now)
        guard timers[index].phase == .running else { return }
        timers[index].phase = .paused
        timers[index].fireDate = nil
        if timers[index].usesAlarmKit {
            try? AlarmManager.shared.pause(id: id)
        } else {
            cancelNotification(id: id)
        }
        persist()
    }

    func resume(id: UUID, now: Date = Date()) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        guard timers[index].phase == .paused, timers[index].remainingSeconds > 0 else { return }
        timers[index].phase = .running
        timers[index].fireDate = now.addingTimeInterval(TimeInterval(timers[index].remainingSeconds))
        if timers[index].usesAlarmKit {
            try? AlarmManager.shared.resume(id: id)
        } else {
            scheduleNotification(for: timers[index])
        }
        persist()
        startTickerIfNeeded()
    }

    func cancel(id: UUID) {
        guard let record = timers.first(where: { $0.id == id }) else { return }
        if record.usesAlarmKit {
            try? AlarmManager.shared.cancel(id: id)
            try? AlarmManager.shared.stop(id: id)
        } else {
            cancelNotification(id: id)
        }
        timers.removeAll { $0.id == id }
        if finishedLabel == record.label {
            finishedLabel = nil
        }
        persist()
    }

    func cancel(sourceKey: String, now: Date = Date()) {
        let ids = timers.filter { $0.sourceKey == sourceKey }.map(\.id)
        for id in ids {
            cancel(id: id)
        }
        refresh(now: now)
    }

    func refresh(now: Date = Date()) {
        var newlyFinished: String?
        for index in timers.indices {
            let updated = CookTimerClock.remainingSeconds(
                fireDate: timers[index].fireDate,
                pausedRemaining: timers[index].remainingSeconds,
                phase: timers[index].phase,
                now: now
            )
            timers[index].remainingSeconds = updated
            if timers[index].phase == .running && updated == 0 {
                timers[index].phase = .done
                timers[index].fireDate = nil
                newlyFinished = timers[index].label
            }
        }
        if let newlyFinished {
            finishedLabel = newlyFinished
        }
        persist()
    }

    func acknowledgeFinished() {
        finishedLabel = nil
        timers.removeAll { $0.phase == .done }
        persist()
    }

    /// Test seam: insert a record without talking to AlarmKit or notifications.
    func replaceTimersForTesting(_ records: [CookTimerRecord]) {
        timers = records
    }

    private func startTickerIfNeeded() {
        guard ticker == nil else { return }
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh(now: Date())
            }
        }
        if let ticker {
            RunLoop.main.add(ticker, forMode: .common)
        }
    }

    private func scheduleSystemTimer(
        id: UUID,
        seconds: Int,
        label: String,
        recipeName: String,
        stepSummary: String
    ) async -> Bool {
        let manager = AlarmManager.shared
        let state: AlarmManager.AuthorizationState
        switch manager.authorizationState {
        case .authorized:
            state = .authorized
        case .notDetermined:
            state = (try? await manager.requestAuthorization()) ?? .denied
        case .denied:
            state = .denied
        @unknown default:
            state = .denied
        }
        guard state == .authorized else { return false }

        let alertTitle = LocalizedStringResource(stringLiteral: label)
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: alertTitle)
        } else {
            alert = AlarmPresentation.Alert(
                title: alertTitle,
                stopButton: AlarmButton(text: "Done", textColor: .white, systemImageName: "checkmark")
            )
        }
        let countdown = AlarmPresentation.Countdown(
            title: LocalizedStringResource(stringLiteral: recipeName),
            pauseButton: AlarmButton(text: "Pause", textColor: .white, systemImageName: "pause.fill")
        )
        let paused = AlarmPresentation.Paused(
            title: "Paused",
            resumeButton: AlarmButton(text: "Resume", textColor: .white, systemImageName: "play.fill")
        )
        let presentation = AlarmPresentation(alert: alert, countdown: countdown, paused: paused)
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: CookTimerAlarmMetadata(recipeName: recipeName, stepSummary: stepSummary),
            tintColor: .blue
        )
        let configuration = AlarmManager.AlarmConfiguration.timer(
            duration: TimeInterval(seconds),
            attributes: attributes
        )
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            return true
        } catch {
            return false
        }
    }

    private func scheduleNotification(for record: CookTimerRecord) {
        guard record.remainingSeconds > 0 else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        let content = UNMutableNotificationContent()
        content.title = "Timer done"
        content.body = record.label
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(record.remainingSeconds),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: notificationID(record.id),
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func cancelNotification(id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [notificationID(id)]
        )
    }

    private func notificationID(_ id: UUID) -> String {
        "cook-timer-\(id.uuidString)"
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(timers) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let saved = try? JSONDecoder().decode([CookTimerRecord].self, from: data) else {
            return
        }
        timers = saved
    }
}
