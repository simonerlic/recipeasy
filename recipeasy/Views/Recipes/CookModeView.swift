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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var stepTitleSize: CGFloat = 34
    @ScaledMetric(relativeTo: .title3) private var stepNoteSize: CGFloat = 20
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

                GeometryReader { proxy in
                    VStack(spacing: 0) {
                        progressHeader
                            .padding(.horizontal, 20)
                            .padding(.top, 8)

                        if let step = currentStep {
                            stepContent(step, availableHeight: proxy.size.height)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            RecipeEmptyState(
                                systemImage: "frying.pan",
                                title: "No steps yet",
                                message: "Add a few steps to this recipe, then come back to cook."
                            )
                        }

                        navigationBar
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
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
        }
        .padding(.bottom, 8)
        .animation(reduceMotion ? nil : RecipeDesign.spring, value: currentIndex)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func stepContent(_ step: CookingStep, availableHeight: CGFloat) -> some View {
        let compactTimer = availableHeight < 700 || dynamicTypeSize >= .xxLarge
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                stepText(step, compact: compactTimer, scale: 1)
                stepText(step, compact: compactTimer, scale: 0.82)
                stepText(step, compact: compactTimer, scale: 0.68)
                ScrollView {
                    stepText(step, compact: compactTimer, scale: 1)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if let duration = step.durationMinutes, duration > 0 {
                timerCard(durationMinutes: duration, compact: compactTimer)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemBackground))
                    .zIndex(1)
            }
        }
    }

    private func stepText(_ step: CookingStep, compact: Bool, scale: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 20) {
            if let imageData = step.imageData,
               let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: compact ? 120 : 220)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: RecipeDesign.panelRadius))
            }

            Text(step.stepDescription)
                .font(.system(size: stepTitleSize * scale, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            if let notes = step.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: stepNoteSize * scale))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timerCard(durationMinutes: Int, compact: Bool) -> some View {
        VStack(spacing: compact ? 12 : 18) {
            Label(timerController.didFinish ? "Time's up" : "Step timer", systemImage: timerController.didFinish ? "bell.fill" : "timer")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            if compact {
                if dynamicTypeSize >= .xxLarge {
                    HStack(alignment: .center, spacing: 16) {
                        timerRing(size: dynamicTypeSize.isAccessibilitySize ? 88 : 96, lineWidth: 10)
                        VStack(spacing: 10) {
                            timerActionButton(
                                title: timerController.isRunning ? "Pause" : "Start",
                                prominent: true
                            ) {
                                if timerController.isRunning {
                                    timerController.pause()
                                } else {
                                    timerController.start()
                                }
                            }
                            timerActionButton(title: "Reset", prominent: false) {
                                timerController.reset(durationMinutes: durationMinutes)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        timerRing(size: 104, lineWidth: 10)
                        timerButtons(durationMinutes: durationMinutes, expands: false)
                    }
                }
            } else {
                timerRing(size: 188, lineWidth: 14)
                timerButtons(durationMinutes: durationMinutes, expands: true)
            }
        }
        .padding(compact ? 14 : 16)
        .recipeCardSurface()
    }

    private func timerRing(size: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: timerController.progress)
                .stroke(RecipeDesign.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.25), value: timerController.progress)

            VStack(spacing: 4) {
                Image(systemName: timerController.isRunning ? "flame.fill" : "frying.pan")
                    .font(size < 150 ? .title2 : .title)
                    .foregroundStyle(timerController.isRunning ? .orange : RecipeDesign.accent)
                    .symbolEffect(.pulse, isActive: timerController.isRunning && !reduceMotion)
                Text(timerController.formattedRemaining)
                    .font(.system(size < 150 ? .title : .largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
        }
        .frame(width: size, height: size)
        .frame(maxWidth: size < 150 ? nil : .infinity)
        .accessibilityLabel("Timer \(timerController.formattedRemaining)")
    }

    @ViewBuilder
    private func timerActionButton(title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        if prominent {
            Button(title, action: action)
                .buttonStyle(.borderedProminent)
                .tint(RecipeDesign.accent)
                .controlSize(.large)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
        } else {
            Button(title, action: action)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
        }
    }

    private func timerButtons(durationMinutes: Int, expands: Bool) -> some View {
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
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)

            Button("Reset") {
                timerController.reset(durationMinutes: durationMinutes)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
        }
        .frame(maxWidth: expands ? .infinity : nil)
    }

    private var navigationBar: some View {
        HStack(spacing: 12) {
            Button {
                goToStep(currentIndex - 1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title2.weight(.semibold))
                    .frame(width: 56, height: 56)
                    .background(Color(.secondarySystemFill))
                    .clipShape(Circle())
            }
            .disabled(currentIndex == 0 || steps.isEmpty)
            .opacity(currentIndex == 0 ? 0.4 : 1)
            .accessibilityLabel("Previous step")

            Button {
                if currentIndex < steps.count - 1 {
                    goToStep(currentIndex + 1)
                } else {
                    timerController.stop(cancelNotification: true)
                    showingCompletion = true
                    timerFinishedCount += 1
                }
            } label: {
                Label(
                    currentIndex < steps.count - 1 ? "Next step" : "Finish",
                    systemImage: currentIndex < steps.count - 1 ? "chevron.right" : "checkmark"
                )
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(RecipeDesign.accent)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(steps.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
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
