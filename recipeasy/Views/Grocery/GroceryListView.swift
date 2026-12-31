//
//  GroceryListView.swift
//  recipeasy
//

import SwiftUI
import SwiftData

struct GroceryListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var initialRecipes: [Recipe] = []
    @State private var recipes: [Recipe] = []
    @State private var store = GroceryListStore.shared
    @State private var showingRecipePicker = false
    @State private var shareText = ""
    @State private var showingShareSheet = false

    private var selectedRecipes: [Recipe] {
        recipes.filter { store.selectedRecipeIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.items.isEmpty {
                    RecipeEmptyState(
                        systemImage: "cart",
                        title: recipes.isEmpty ? "No recipes yet" : "Your list is empty",
                        message: recipes.isEmpty
                            ? "Save a recipe first, then come back to build a shopping list."
                            : "Choose one or more saved recipes and Recipeasy will merge the ingredients for you.",
                        actionTitle: recipes.isEmpty ? nil : "Choose Recipes",
                        action: recipes.isEmpty ? nil : { showingRecipePicker = true }
                    )
                } else {
                    listContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Grocery List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showingRecipePicker = true
                        } label: {
                            Label("Choose Recipes", systemImage: "checklist")
                        }
                        Button {
                            shareText = store.exportText(recipeNames: selectedRecipes.map(\.name))
                            showingShareSheet = true
                        } label: {
                            Label("Share List", systemImage: "square.and.arrow.up")
                        }
                        .disabled(store.items.isEmpty)
                        if store.items.contains(where: \.isChecked) {
                            Button {
                                withAnimation(reduceMotion ? nil : RecipeDesign.spring) {
                                    store.clearChecked()
                                }
                            } label: {
                                Label("Clear Checked", systemImage: "checkmark.circle")
                            }
                        }
                        if !store.items.isEmpty || !store.selectedRecipeIDs.isEmpty {
                            Button(role: .destructive) {
                                store.clearAll()
                            } label: {
                                Label("Clear List", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingRecipePicker) {
                GroceryRecipePickerView(
                    recipes: recipes,
                    selectedIDs: Set(store.selectedRecipeIDs),
                    onSave: { ids in
                        loadRecipes()
                        store.setSelectedRecipeIDs(Array(ids), recipes: recipes)
                    }
                )
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingShareSheet) {
                ActivityShareSheet(items: [shareText])
            }
            .onAppear {
                loadRecipes()
                store.rebuild(from: recipes)
            }
            .task {
                loadRecipes()
                store.rebuild(from: recipes)
            }
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !selectedRecipes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(selectedRecipes) { recipe in
                            RecipeChip(title: recipe.name, tint: RecipeDesign.accent, filled: true)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
            }

            List {
                ForEach(store.items) { item in
                    GroceryItemRow(item: item) {
                        withAnimation(reduceMotion ? nil : RecipeDesign.spring) {
                            store.toggleItem(item)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            withAnimation(reduceMotion ? nil : RecipeDesign.spring) {
                                store.removeItem(item)
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }

    private func loadRecipes() {
        let descriptor = FetchDescriptor<Recipe>(
            sortBy: [SortDescriptor(\.dateModified, order: .reverse)]
        )
        let fetched = (try? modelContext.fetch(descriptor)) ?? []
        recipes = fetched.isEmpty ? initialRecipes : fetched
    }
}

struct GroceryItemRow: View {
    let item: GroceryListItem
    let onToggle: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isChecked ? .green : .secondary)
                    .font(.title3)
                    .symbolEffect(.bounce, value: reduceMotion ? false : item.isChecked)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.body)
                        .strikethrough(item.isChecked)
                        .foregroundStyle(item.isChecked ? .secondary : .primary)
                    let quantity = GroceryListMerger.quantityText(for: item).trimmingCharacters(in: .whitespaces)
                    if !quantity.isEmpty {
                        Text(quantity)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !item.notes.isEmpty {
                        Text(item.notes.joined(separator: ", "))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .opacity(item.isChecked ? 0.72 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: item.isChecked)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(item.isChecked ? [.isSelected] : [])
    }

    private var accessibilityLabel: String {
        let quantity = GroceryListMerger.quantityText(for: item).trimmingCharacters(in: .whitespaces)
        let notes = item.notes.joined(separator: ", ")
        let details = [quantity, notes].filter { !$0.isEmpty }.joined(separator: ", ")
        let state = item.isChecked ? "checked" : "unchecked"
        if details.isEmpty {
            return "\(item.name), \(state)"
        }
        return "\(item.name), \(details), \(state)"
    }
}

struct GroceryRecipePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let recipes: [Recipe]
    @State private var selectedIDs: Set<UUID>
    let onSave: (Set<UUID>) -> Void

    init(recipes: [Recipe], selectedIDs: Set<UUID>, onSave: @escaping (Set<UUID>) -> Void) {
        self.recipes = recipes
        self._selectedIDs = State(initialValue: selectedIDs)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    RecipeEmptyState(
                        systemImage: "book.closed",
                        title: "No recipes yet",
                        message: "Save a recipe first to build a grocery list."
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(recipes) { recipe in
                                Button {
                                    if selectedIDs.contains(recipe.id) {
                                        selectedIDs.remove(recipe.id)
                                    } else {
                                        selectedIDs.insert(recipe.id)
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(recipe.name)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text("\(recipe.ingredients.count) ingredients")
                                                .font(.footnote)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: selectedIDs.contains(recipe.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(selectedIDs.contains(recipe.id) ? RecipeDesign.accent : .secondary)
                                            .font(.title3)
                                    }
                                    .padding()
                                    .recipeCardSurface()
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("Choose Recipes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add") {
                        onSave(selectedIDs)
                        dismiss()
                    }
                    .disabled(selectedIDs.isEmpty)
                }
            }
        }
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
