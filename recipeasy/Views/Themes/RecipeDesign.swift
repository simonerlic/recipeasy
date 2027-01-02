//
//  RecipeDesign.swift
//  recipeasy
//
//  Shared tokens and controls that match Recipeasy's established screens:
//  system blue actions, 12-pt cards, capsule chips, and short springs.
//

import SwiftUI

enum RecipeDesign {
    static let accent = Color.blue
    static let cardRadius: CGFloat = 12
    static let panelRadius: CGFloat = 16
    static let chipRadius: CGFloat = 8
    static let sectionSpacing: CGFloat = 16
    static let chipHorizontalPadding: CGFloat = 8
    static let chipVerticalPadding: CGFloat = 4

    static let spring = Animation.spring(response: 0.3, dampingFraction: 0.8)
    static let snappy = Animation.snappy
}

struct RecipeCardSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: RecipeDesign.cardRadius))
            .shadow(
                color: colorScheme == .dark ? .black.opacity(0.3) : .black.opacity(0.1),
                radius: colorScheme == .dark ? 8 : 4,
                x: 0,
                y: colorScheme == .dark ? 4 : 2
            )
            .overlay(
                RoundedRectangle(cornerRadius: RecipeDesign.cardRadius)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
            )
    }
}

extension View {
    func recipeCardSurface() -> some View {
        modifier(RecipeCardSurface())
    }
}

struct RecipeChip: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = .gray
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            Text(title)
        }
        .font(.caption)
        .padding(.horizontal, RecipeDesign.chipHorizontalPadding)
        .padding(.vertical, RecipeDesign.chipVerticalPadding)
        .background(filled ? RecipeDesign.accent : tint.opacity(0.15))
        .foregroundStyle(filled ? .white : (tint == .gray ? Color.primary : tint))
        .clipShape(Capsule())
    }
}

struct RecipePrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(RecipeDesign.accent)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: RecipeDesign.cardRadius))
        }
        .buttonStyle(.plain)
    }
}

struct RecipeEmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 40))
                .foregroundStyle(RecipeDesign.accent)
                .frame(width: 72, height: 72)
                .background(RecipeDesign.accent.opacity(0.12))
                .clipShape(Circle())

            Text(title)
                .font(.title3.bold())

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if let actionTitle, let action {
                RecipePrimaryButton(title: actionTitle, action: action)
                    .padding(.horizontal, 40)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
