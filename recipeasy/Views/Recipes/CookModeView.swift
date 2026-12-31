//
//  CookModeView.swift
//  recipeasy
//

import SwiftUI
import UIKit

struct CookModeView: View {
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe

    @State private var currentIndex = 0
    @State private var timerController = CookTimerController()

    private var steps: [CookingStep] {
        recipe.steps.sorted { $0.orderIndex < $1.orderIndex }
    }

    private var currentStep: CookingStep? {
        guard steps.indices.contains(currentIndex) else { return nil }
        return steps[currentIndex]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let step = currentStep {
                    stepContent(step)
                } else {
                    Text("This recipe has no steps yet.")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                controls
            }
            .background(Color(.systemBackground))
            .navigationTitle(recipe.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        timerController.stop(cancelNotification: true)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text("Step \(min(currentIndex + 1, max(steps.count, 1))) of \(max(steps.count, 1))")
                        .font(.headline)
                }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            CookTimerController.requestNotificationPermission()
            prepareTimerForCurrentStep()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            timerController.stop(cancelNotification: true)
        }
        .onChange(of: currentIndex) { _, _ in
            prepareTimerForCurrentStep()
        }
        .alert("Timer done", isPresented: Binding(
            get: { timerController.didFinish },
            set: { if !$0 { timerController.didFinish = false } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(currentStep?.stepDescription ?? "This step's timer finished.")
        }
    }

    @ViewBuilder
    private func stepContent(_ step: CookingStep) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let imageData = step.imageData,
                   let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Text(step.stepDescription)
                    .font(.largeTitle.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let notes = step.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                if let duration = step.durationMinutes, duration > 0 {
                    timerCard(durationMinutes: duration)
                }
            }
            .padding(24)
        }
    }

    private func timerCard(durationMinutes: Int) -> some View {
        VStack(spacing: 16) {
            Label("Step timer", systemImage: "timer")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(timerController.formattedRemaining)
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity)

            HStack(spacing: 12) {
                Button(timerController.isRunning ? "Pause" : "Start") {
                    if timerController.isRunning {
                        timerController.pause()
                    } else {
                        timerController.start()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Button("Reset") {
                    timerController.reset(durationMinutes: durationMinutes)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                currentIndex = max(currentIndex - 1, 0)
            } label: {
                Label("Previous", systemImage: "chevron.left")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(currentIndex == 0)

            Button {
                if currentIndex < steps.count - 1 {
                    currentIndex += 1
                } else {
                    timerController.stop(cancelNotification: true)
                    dismiss()
                }
            } label: {
                Label(currentIndex < steps.count - 1 ? "Next" : "Finish", systemImage: currentIndex < steps.count - 1 ? "chevron.right" : "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(steps.isEmpty)
        }
        .padding()
        .background(.bar)
    }

    private func prepareTimerForCurrentStep() {
        guard let step = currentStep else { return }
        timerController.prepare(
            stepID: step.id,
            durationMinutes: step.durationMinutes,
            recipeName: recipe.name,
            stepDescription: step.stepDescription
        )
    }
}
