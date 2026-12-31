//
//  GroceryListView.swift
//  recipeasy
//

import SwiftUI
import SwiftData

struct GroceryListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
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
                    emptyState
                } else {
                    listContent
                }
            }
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
                                store.clearChecked()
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
                if store.selectedRecipeIDs.isEmpty {
                    showingRecipePicker = true
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("No groceries yet")
                .font(.title3.bold())
            Text("Choose one or more saved recipes to build a merged shopping list.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                showingRecipePicker = true
            } label: {
                Text("Choose Recipes")
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var listContent: some View {
        List {
            if !selectedRecipes.isEmpty {
                Section("Recipes") {
                    ForEach(selectedRecipes) { recipe in
                        Text(recipe.name)
                    }
                }
            }

            Section("Items") {
                ForEach(store.items) { item in
                    Button {
                        store.toggleItem(item)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.isChecked ? .green : .secondary)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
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
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func loadRecipes() {
        let descriptor = FetchDescriptor<Recipe>(
            sortBy: [SortDescriptor(\.dateModified, order: .reverse)]
        )
        recipes = (try? modelContext.fetch(descriptor)) ?? []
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
            List {
                if recipes.isEmpty {
                    Text("Save a recipe first to build a grocery list.")
                        .foregroundStyle(.secondary)
                } else {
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
                                        .foregroundStyle(.primary)
                                    Text("\(recipe.ingredients.count) ingredients")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedIDs.contains(recipe.id) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                    }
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
