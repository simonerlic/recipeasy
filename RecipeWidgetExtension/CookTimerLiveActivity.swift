//
//  CookTimerLiveActivity.swift
//  RecipeWidgetExtension
//
//  Shows AlarmKit cooking countdowns on the Lock Screen and Dynamic Island.
//

import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

struct CookTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<CookTimerAlarmMetadata>.self) { context in
            lockScreen(context: context)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.35))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .foregroundStyle(.blue)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdownText(context.state)
                        .font(.headline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.metadata?.stepSummary ?? "Cooking timer")
                        .font(.caption)
                        .lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(.blue)
            } compactTrailing: {
                countdownText(context.state)
                    .font(.caption.monospacedDigit())
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(.blue)
            }
        }
    }

    private func lockScreen(context: ActivityViewContext<AlarmAttributes<CookTimerAlarmMetadata>>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(context.attributes.metadata?.recipeName ?? "Recipeasy")
                    .font(.headline)
                Text(context.attributes.metadata?.stepSummary ?? "Cooking timer")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            countdownText(context.state)
                .font(.title.monospacedDigit().weight(.semibold))
        }
    }

    @ViewBuilder
    private func countdownText(_ state: AlarmPresentationState) -> some View {
        switch state.mode {
        case .countdown(let countdown):
            if countdown.fireDate > Date.now {
                Text(timerInterval: Date.now...countdown.fireDate, countsDown: true)
            } else {
                Text("0:00")
            }
        case .paused(let paused):
            Text(CookTimerWidgetClock.formatted(Int(paused.totalCountdownDuration - paused.previouslyElapsedDuration)))
        case .alert:
            Text("Done")
        @unknown default:
            Text("Timer")
        }
    }
}

private enum CookTimerWidgetClock {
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
}
