//
//  CookTimerController.swift
//  recipeasy
//
//  Runs an optional per-step cooking timer and posts a local notification
//  when the timer finishes.
//

import Foundation
import UserNotifications

@Observable
final class CookTimerController {
    var remainingSeconds: Int = 0
    var totalSeconds: Int = 0
    var isRunning = false
    var didFinish = false

    private var timer: Timer?
    private var activeStepID: UUID?
    private var recipeName = ""
    private var stepDescription = ""

    var formattedRemaining: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(max(1 - (Double(remainingSeconds) / Double(totalSeconds)), 0), 1)
    }

    func prepare(stepID: UUID, durationMinutes: Int?, recipeName: String, stepDescription: String) {
        stop(cancelNotification: true)
        activeStepID = stepID
        self.recipeName = recipeName
        self.stepDescription = stepDescription
        remainingSeconds = max(durationMinutes ?? 0, 0) * 60
        totalSeconds = remainingSeconds
        didFinish = false
        isRunning = false
    }

    func start() {
        guard remainingSeconds > 0, !isRunning else { return }
        isRunning = true
        didFinish = false
        scheduleNotification()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func pause() {
        isRunning = false
        timer?.invalidate()
        timer = nil
        cancelNotification()
    }

    func reset(durationMinutes: Int?) {
        pause()
        remainingSeconds = max(durationMinutes ?? 0, 0) * 60
        totalSeconds = remainingSeconds
        didFinish = false
    }

    func stop(cancelNotification: Bool) {
        pause()
        if cancelNotification {
            self.cancelNotification()
        }
    }

    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func tick() {
        guard remainingSeconds > 0 else {
            finish()
            return
        }
        remainingSeconds -= 1
        if remainingSeconds == 0 {
            finish()
        }
    }

    private func finish() {
        remainingSeconds = 0
        isRunning = false
        didFinish = true
        timer?.invalidate()
        timer = nil
    }

    private func notificationID() -> String {
        "cook-timer-\(activeStepID?.uuidString ?? "step")"
    }

    private func scheduleNotification() {
        guard remainingSeconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Timer done"
        content.body = "\(recipeName): \(stepDescription)"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(remainingSeconds),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: notificationID(),
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [notificationID()]
        )
    }
}
