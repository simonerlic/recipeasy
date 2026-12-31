//
//  GroceryListStore.swift
//  recipeasy
//
//  Persists the current grocery list, selected recipes, and checked items.
//

import Foundation
import SwiftData

struct GroceryListSnapshot: Codable, Equatable {
    var selectedRecipeIDs: [UUID]
    var items: [GroceryListItem]
}

@Observable
final class GroceryListStore {
    static let shared = GroceryListStore()

    private let fileURL: URL
    private(set) var snapshot: GroceryListSnapshot

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            self.fileURL = directory.appendingPathComponent("grocery-list.json")
        }
        self.snapshot = Self.load(from: self.fileURL) ?? GroceryListSnapshot(selectedRecipeIDs: [], items: [])
    }

    var selectedRecipeIDs: [UUID] {
        snapshot.selectedRecipeIDs
    }

    var items: [GroceryListItem] {
        snapshot.items
    }

    func rebuild(from recipes: [Recipe]) {
        let selected = recipes.filter { snapshot.selectedRecipeIDs.contains($0.id) }
        let inputs = selected.flatMap { recipe in
            recipe.ingredients.map { ingredient in
                GroceryIngredientInput(
                    name: ingredient.name,
                    amount: ingredient.amount,
                    unit: ingredient.unit,
                    notes: ingredient.notes,
                    recipeName: recipe.name
                )
            }
        }
        snapshot.items = GroceryListMerger.mergePreservingChecks(inputs, previousItems: snapshot.items)
        snapshot.selectedRecipeIDs = selected.map(\.id)
        save()
    }

    func setSelectedRecipeIDs(_ ids: [UUID], recipes: [Recipe]) {
        snapshot.selectedRecipeIDs = ids
        rebuild(from: recipes)
    }

    func toggleItem(_ item: GroceryListItem) {
        guard let index = snapshot.items.firstIndex(where: { $0.id == item.id }) else { return }
        snapshot.items[index].isChecked.toggle()
        save()
    }

    func clearChecked() {
        snapshot.items.removeAll { $0.isChecked }
        save()
    }

    func clearAll() {
        snapshot = GroceryListSnapshot(selectedRecipeIDs: [], items: [])
        save()
    }

    func exportText(recipeNames: [String]) -> String {
        GroceryListMerger.exportText(items: snapshot.items, recipeNames: recipeNames)
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            print("Failed to save grocery list: \(error)")
        }
    }

    private static func load(from url: URL) -> GroceryListSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(GroceryListSnapshot.self, from: data)
    }
}
