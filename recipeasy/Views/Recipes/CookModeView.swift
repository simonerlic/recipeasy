//
//  CookModeView.swift
//  recipeasy
//

import SwiftUI
import UIKit

struct CookModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    let recipe: Recipe

    @State private var currentIndex = 0
    @State private var timerController = CookTimerController()
    @State private var showingCompletion = false
    @State private var stepChangeCount = 0
    @State private var timerFinishedCount = 0

    private var steps: [CookingStep] {
        recipe.steps.sorted { $0.orderIndex < $1.orderIndex }
    }

    private var currentStep: CookingStep? {
        guard steps.indices.contains(currentIndex) else { return nil }
        return steps[currentIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                background

                VStack(spacing: 0) {
                    progressHeader
                        .padding(.horizontal, 20)
                        .padding(.top, 8)

                    if let step = currentStep {
                        stepContent(step)
                    } else {
                        RecipeEmptyState(
                            systemImage: "frying.pan",
                            title: "No steps yet",
                            message: "Add a few steps to this recipe, then come back to cook."
                        )
                    }

                    controls
                }

                if showingCompletion {
                    completionOverlay
                }
            }
            .navigationTitle(recipe.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        timerController.stop(cancelNotification: true)
                        dismiss()
                    }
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
        .onChange(of: timerController.didFinish) { _, finished in
            if finished {
                timerFinishedCount += 1
            }
        }
        .sensoryFeedback(.selection, trigger: stepChangeCount)
        .sensoryFeedback(.success, trigger: timerFinishedCount)
        .gesture(swipeGesture)
    }

    private var background: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color(.systemBackground), Color.blue.opacity(0.18)]
                : [Color(.systemBackground), Color.blue.opacity(0.08)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var progressHeader: some View {
        VStack(spacing: 10) {
            Text(CookModeCopy.progressLabel(stepIndex: currentIndex, totalSteps: steps.count))
                .font(.headline)
            HStack(spacing: 8) {
                ForEach(steps.indices, id: \.self) { index in
                    Capsule()
                        .fill(index <= currentIndex ? RecipeDesign.accent : Color.gray.opacity(0.25))
                        .frame(height: 8)
                        .frame(maxWidth: .infinity)
                }
            }
            Text(CookModeCopy.encouragement(stepIndex: currentIndex, totalSteps: steps.count))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.bottom, 8)
        .animation(reduceMotion ? nil : RecipeDesign.spring, value: currentIndex)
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
                        .clipShape(RoundedRectangle(cornerRadius: RecipeDesign.panelRadius))
                }

                Text(step.stepDescription)
                    .font(.largeTitle.weight(.semibold))
                    .minimumScaleFactor(0.7)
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
        VStack(spacing: 18) {
            Label(timerController.didFinish ? "Time's up" : "Step timer", systemImage: timerController.didFinish ? "bell.fill" : "timer")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.18), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: timerController.progress)
                    .stroke(RecipeDesign.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .linear(duration: 0.25), value: timerController.progress)

                VStack(spacing: 6) {
                    Image(systemName: timerController.isRunning ? "flame.fill" : "frying.pan")
                        .font(.title)
                        .foregroundStyle(timerController.isRunning ? .orange : RecipeDesign.accent)
                        .symbolEffect(.pulse, isActive: timerController.isRunning && !reduceMotion)
                    Text(timerController.formattedRemaining)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
            }
            .frame(width: 220, height: 220)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Timer \(timerController.formattedRemaining)")

            HStack(spacing: 12) {
                Button(timerController.isRunning ? "Pause" : "Start") {
                    if timerController.isRunning {
                        timerController.pause()
                    } else {
                        timerController.start()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(RecipeDesign.accent)
                .controlSize(.large)

                Button("Reset") {
                    timerController.reset(durationMinutes: durationMinutes)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding()
        .recipeCardSurface()
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                goToStep(currentIndex - 1)
            } label: {
                Label("Previous", systemImage: "chevron.left")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.bordered)
            .disabled(currentIndex == 0)

            Button {
                if currentIndex < steps.count - 1 {
                    goToStep(currentIndex + 1)
                } else {
                    timerController.stop(cancelNotification: true)
                    showingCompletion = true
                    timerFinishedCount += 1
                }
            } label: {
                Label(currentIndex < steps.count - 1 ? "Next" : "Finish", systemImage: currentIndex < steps.count - 1 ? "chevron.right" : "checkmark")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(RecipeDesign.accent)
            .disabled(steps.isEmpty)
        }
        .padding()
        .background(.bar)
    }

    private var completionOverlay: some View {
        VStack(spacing: 18) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(RecipeDesign.accent)
                .symbolEffect(.bounce, isActive: !reduceMotion)
            Text(CookModeCopy.completionTitle)
                .font(.largeTitle.bold())
            Text(CookModeCopy.completionMessage)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            RecipePrimaryButton(title: "Back to recipe", systemImage: "fork.knife") {
                dismiss()
            }
            .padding(.horizontal, 24)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 40)
            .onEnded { value in
                if value.translation.width < -60 {
                    if currentIndex < steps.count - 1 {
                        goToStep(currentIndex + 1)
                    }
                } else if value.translation.width > 60 {
                    goToStep(currentIndex - 1)
                }
            }
    }

    private func goToStep(_ index: Int) {
        let clamped = min(max(index, 0), max(steps.count - 1, 0))
        guard clamped != currentIndex else { return }
        if reduceMotion {
            currentIndex = clamped
        } else {
            withAnimation(RecipeDesign.spring) {
                currentIndex = clamped
            }
        }
        stepChangeCount += 1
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
