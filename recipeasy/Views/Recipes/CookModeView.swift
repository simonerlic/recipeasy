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
    @State private var timerStore = CookTimerStore()
    @State private var showingCompletion = false
    @State private var stepChangeCount = 0
    @State private var timerFinishedCount = 0
    @State private var timerDraft: CookTimerDraft?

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

                        if timerDraft == nil {
                            if !timerStore.timers.isEmpty {
                                timerPills
                            }

                            navigationBar
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                }

                if let finished = timerStore.finishedLabel {
                    timerFinishedBanner(finished)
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
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            timerStore.refresh()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: timerStore.finishedLabel) { _, label in
            if label != nil {
                timerFinishedCount += 1
            }
        }
        .sensoryFeedback(.selection, trigger: stepChangeCount)
        .sensoryFeedback(.success, trigger: timerFinishedCount)
        .gesture(swipeGesture)
        .sheet(item: $timerDraft) { draft in
            CookTimerSetupSheet(draft: draft) { seconds in
                Task {
                    await timerStore.start(
                        sourceKey: draft.sourceKey,
                        label: draft.label,
                        phrase: draft.phrase,
                        seconds: seconds,
                        recipeName: recipe.name,
                        stepSummary: draft.stepSummary
                    )
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color(.systemBackground))
        }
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
        let compact = availableHeight < 700 || dynamicTypeSize >= .xxLarge
        ViewThatFits(in: .vertical) {
            stepText(step, compact: compact, scale: 1)
            stepText(step, compact: compact, scale: 0.82)
            stepText(step, compact: compact, scale: 0.68)
            ScrollView {
                stepText(step, compact: compact, scale: 1)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func stepText(_ step: CookingStep, compact: Bool, scale: CGFloat) -> some View {
        let parsed = CookDurationParser.timers(
            stepDescription: step.stepDescription,
            notes: step.notes,
            durationMinutes: step.durationMinutes
        )

        return VStack(alignment: .leading, spacing: compact ? 12 : 20) {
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

            highlightedText(
                step.stepDescription,
                matches: parsed.description,
                step: step,
                fontSize: stepTitleSize * scale,
                weight: .semibold,
                color: .primary
            )

            if let notes = step.notes, !notes.isEmpty {
                highlightedText(
                    notes,
                    matches: parsed.notes,
                    step: step,
                    fontSize: stepNoteSize * scale,
                    weight: .regular,
                    color: .secondary
                )
            }

            if let fallback = parsed.fallback {
                timerPhraseButton(
                    match: fallback,
                    step: step,
                    fontSize: stepNoteSize * scale
                )
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func highlightedText(
        _ text: String,
        matches: [CookDurationMatch],
        step: CookingStep,
        fontSize: CGFloat,
        weight: Font.Weight,
        color: Color
    ) -> some View {
        CookPhraseFlow(spacing: 6, lineSpacing: 8) {
            ForEach(phraseTokens(in: text, matches: matches)) { token in
                if let match = token.match {
                    timerPhraseButton(match: match, step: step, fontSize: fontSize)
                } else {
                    Text(token.text)
                        .font(.system(size: fontSize, weight: weight))
                        .foregroundStyle(color)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timerPhraseButton(match: CookDurationMatch, step: CookingStep, fontSize: CGFloat) -> some View {
        let sourceKey = sourceKey(step: step, match: match)
        let timer = timerStore.timer(for: sourceKey)
        let phase = timer?.phase

        return Button {
            openTimer(match: match, step: step)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: phase == .done ? "checkmark.circle.fill" : "timer")
                    .font(.system(size: max(fontSize * 0.55, 16), weight: .semibold))
                Text(phraseLabel(match: match, timer: timer))
                    .font(.system(size: fontSize, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(phraseForeground(phase))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(phraseBackground(phase))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(match: match, timer: timer))
    }

    private var timerPills: some View {
        VStack(spacing: 8) {
            ForEach(timerStore.timers) { timer in
                HStack(spacing: 10) {
                    Button {
                        if timer.phase == .running {
                            timerStore.pause(id: timer.id)
                        } else if timer.phase == .paused {
                            timerStore.resume(id: timer.id)
                        } else {
                            timerStore.acknowledgeFinished()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: timer.phase == .done ? "bell.fill" : (timer.phase == .paused ? "play.fill" : "pause.fill"))
                                .font(.headline)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(timer.label)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(timer.phase == .done ? "Done" : timer.formattedRemaining)
                                    .font(.headline.monospacedDigit())
                                    .contentTransition(reduceMotion ? .identity : .numericText())
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(timer.label), \(timer.phase == .done ? "done" : timer.formattedRemaining)")
                    .accessibilityHint(timer.phase == .running ? "Pauses the timer" : "Resumes the timer")

                    Button {
                        timerStore.cancel(id: timer.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.headline.weight(.semibold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cancel \(timer.label)")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Color(.systemBackground))
    }

    private func timerFinishedBanner(_ label: String) -> some View {
        VStack {
            Spacer()
            Text("\(label) is done")
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(.bottom, 150)
                .onTapGesture {
                    timerStore.acknowledgeFinished()
                }
        }
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        .allowsHitTesting(true)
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

    private func openTimer(match: CookDurationMatch, step: CookingStep) {
        let key = sourceKey(step: step, match: match)
        if let existing = timerStore.timer(for: key), existing.phase != .done {
            if existing.phase == .running {
                timerStore.pause(id: existing.id)
            } else {
                timerStore.resume(id: existing.id)
            }
            return
        }
        let summary = CookDurationParser.shortStepSummary(step.stepDescription)
        timerDraft = CookTimerDraft(
            sourceKey: key,
            phrase: match.phrase,
            defaultSeconds: match.defaultSeconds,
            label: "\(recipe.name) · \(summary)",
            stepSummary: summary,
            isPerSide: match.isPerSide,
            isApproximate: match.isApproximate,
            rangeNote: match.lowerSeconds == match.defaultSeconds
                ? nil
                : "Recipe says \(CookDurationParser.formattedDuration(seconds: match.lowerSeconds))–\(CookDurationParser.formattedDuration(seconds: match.defaultSeconds))"
        )
    }

    private func sourceKey(step: CookingStep, match: CookDurationMatch) -> String {
        if match.isFallback {
            return "\(step.id.uuidString)-fallback"
        }
        return "\(step.id.uuidString)-\(match.utf16Location)-\(match.phrase)"
    }

    private func phraseLabel(match: CookDurationMatch, timer: CookTimerRecord?) -> String {
        guard let timer else { return match.phrase }
        switch timer.phase {
        case .running, .paused:
            return "\(match.phrase) · \(timer.formattedRemaining)"
        case .done:
            return "\(match.phrase) · Done"
        }
    }

    private func phraseForeground(_ phase: CookTimerPhase?) -> Color {
        switch phase {
        case .running: return .orange
        case .paused: return .orange
        case .done: return .green
        case nil: return RecipeDesign.accent
        }
    }

    private func phraseBackground(_ phase: CookTimerPhase?) -> Color {
        switch phase {
        case .running, .paused: return Color.orange.opacity(0.14)
        case .done: return Color.green.opacity(0.14)
        case nil: return RecipeDesign.accent.opacity(0.12)
        }
    }

    private func accessibilityLabel(match: CookDurationMatch, timer: CookTimerRecord?) -> String {
        guard let timer else { return "Set timer, \(match.phrase)" }
        switch timer.phase {
        case .running: return "\(match.phrase), \(timer.formattedRemaining) remaining"
        case .paused: return "\(match.phrase), paused at \(timer.formattedRemaining)"
        case .done: return "\(match.phrase), done"
        }
    }

    private func phraseTokens(in text: String, matches: [CookDurationMatch]) -> [CookPhraseToken] {
        let nsText = text as NSString
        var tokens: [CookPhraseToken] = []
        var cursor = 0

        for match in matches {
            if match.utf16Location > cursor {
                tokens.append(contentsOf: wordTokens(nsText.substring(with: NSRange(location: cursor, length: match.utf16Location - cursor))))
            }
            tokens.append(CookPhraseToken(text: match.phrase, match: match))
            cursor = match.utf16Location + match.utf16Length
        }
        if cursor < nsText.length {
            tokens.append(contentsOf: wordTokens(nsText.substring(from: cursor)))
        }
        return tokens
    }

    private func wordTokens(_ text: String) -> [CookPhraseToken] {
        text.split(whereSeparator: \.isWhitespace).map { CookPhraseToken(text: String($0), match: nil) }
    }
}

private struct CookPhraseToken: Identifiable {
    let id = UUID()
    let text: String
    let match: CookDurationMatch?
}

struct CookTimerDraft: Identifiable {
    let id = UUID()
    let sourceKey: String
    let phrase: String
    let defaultSeconds: Int
    let label: String
    let stepSummary: String
    let isPerSide: Bool
    let isApproximate: Bool
    let rangeNote: String?
}

private struct CookTimerSetupSheet: View {
    let draft: CookTimerDraft
    let onStart: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var seconds: Int

    init(draft: CookTimerDraft, onStart: @escaping (Int) -> Void) {
        self.draft = draft
        self.onStart = onStart
        _minutes = State(initialValue: draft.defaultSeconds / 60)
        _seconds = State(initialValue: draft.defaultSeconds % 60)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text(draft.label)
                    .font(.headline)
                Text(draft.phrase)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                if draft.isPerSide {
                    Text("This time is per side.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let rangeNote = draft.rangeNote {
                    Text(rangeNote)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if draft.isApproximate {
                    Text("Adjusted from an approximate time.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 16) {
                    durationStepper(title: "Min", value: $minutes, range: 0...240)
                    durationStepper(title: "Sec", value: $seconds, range: 0...59)
                }

                Button {
                    let total = max(minutes * 60 + seconds, 1)
                    onStart(total)
                    dismiss()
                } label: {
                    Text("Start timer")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(RecipeDesign.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }
            .padding(24)
            .navigationTitle("Set timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func durationStepper(title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button {
                    value.wrappedValue = max(value.wrappedValue - 1, range.lowerBound)
                } label: {
                    Image(systemName: "minus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(Color(.secondarySystemFill))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Text("\(value.wrappedValue)")
                    .font(.largeTitle.monospacedDigit().weight(.semibold))
                    .frame(minWidth: 56)

                Button {
                    value.wrappedValue = min(value.wrappedValue + 1, range.upperBound)
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(Color(.secondarySystemFill))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct CookPhraseFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: ProposedViewSize(width: bounds.width, height: bounds.height), subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            let remaining = max(bounds.width - origin.x, 0)
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(width: remaining, height: nil)
            )
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0

        for subview in subviews {
            let limit = maxWidth.isFinite ? maxWidth : nil
            let natural = subview.sizeThatFits(.unspecified)
            var size = subview.sizeThatFits(ProposedViewSize(width: limit, height: nil))
            if let limit {
                size.width = min(max(size.width, 0), limit)
            }
            let wraps = size.height > natural.height + 1
            if wraps, let limit {
                size.width = limit
            }
            if x > 0 && (wraps || x + size.width > maxWidth) {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            if wraps {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            } else {
                x += size.width + spacing
            }
            width = max(width, min(max(x - spacing, size.width), maxWidth.isFinite ? maxWidth : size.width))
        }

        return (CGSize(width: width, height: y + rowHeight), origins)
    }
}
