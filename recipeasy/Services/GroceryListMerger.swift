//
//  GroceryListMerger.swift
//  recipeasy
//
//  Combines ingredients from one or more recipes into a shopping list.
//  Items merge only when the ingredient name and unit both match.
//

import Foundation

struct GroceryIngredientInput: Equatable {
    var name: String
    var amount: Double
    var unit: String
    var notes: String?
    var recipeName: String
}

struct GroceryListItem: Identifiable, Equatable, Codable {
    var id: UUID
    var name: String
    var amount: Double
    var unit: String
    var notes: [String]
    var recipeNames: [String]
    var isChecked: Bool

    var mergeKey: String {
        GroceryListMerger.mergeKey(name: name, unit: unit)
    }

    init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        unit: String,
        notes: [String] = [],
        recipeNames: [String] = [],
        isChecked: Bool = false
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.unit = unit
        self.notes = notes
        self.recipeNames = recipeNames
        self.isChecked = isChecked
    }
}

enum GroceryListMerger {
    static func merge(_ ingredients: [GroceryIngredientInput]) -> [GroceryListItem] {
        var buckets: [String: GroceryListItem] = [:]
        var order: [String] = []

        for ingredient in ingredients {
            let trimmedName = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { continue }

            let key = mergeKey(name: trimmedName, unit: ingredient.unit)
            if var existing = buckets[key] {
                if isCombinable(amount: existing.amount) && isCombinable(amount: ingredient.amount) {
                    existing.amount += ingredient.amount
                } else if isCombinable(amount: ingredient.amount) && !isCombinable(amount: existing.amount) {
                    existing.amount = ingredient.amount
                }
                existing.notes = uniqued(existing.notes + noteValues(ingredient.notes))
                existing.recipeNames = uniqued(existing.recipeNames + [ingredient.recipeName])
                buckets[key] = existing
            } else {
                buckets[key] = GroceryListItem(
                    name: trimmedName,
                    amount: ingredient.amount,
                    unit: displayUnit(ingredient.unit),
                    notes: noteValues(ingredient.notes),
                    recipeNames: ingredient.recipeName.isEmpty ? [] : [ingredient.recipeName]
                )
                order.append(key)
            }
        }

        return order.compactMap { buckets[$0] }
    }

    static func mergePreservingChecks(
        _ ingredients: [GroceryIngredientInput],
        previousItems: [GroceryListItem]
    ) -> [GroceryListItem] {
        let checkedKeys = Set(previousItems.filter(\.isChecked).map(\.mergeKey))
        return merge(ingredients).map { item in
            var updated = item
            updated.isChecked = checkedKeys.contains(item.mergeKey)
            if let previous = previousItems.first(where: { $0.mergeKey == item.mergeKey }) {
                updated.id = previous.id
            }
            return updated
        }
    }

    static func mergeKey(name: String, unit: String) -> String {
        "\(normalizeName(name))|\(normalizeUnit(unit))"
    }

    static func normalizeName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func normalizeUnit(_ unit: String) -> String {
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch trimmed {
        case "cups", "cup", "c":
            return "cup"
        case "tablespoon", "tablespoons", "tbsp", "tbs":
            return "tbsp"
        case "teaspoon", "teaspoons", "tsp":
            return "tsp"
        case "ounce", "ounces", "oz":
            return "oz"
        case "pound", "pounds", "lb", "lbs":
            return "lb"
        case "gram", "grams", "g":
            return "g"
        case "kilogram", "kilograms", "kg":
            return "kg"
        case "milliliter", "milliliters", "millilitre", "millilitres", "ml":
            return "ml"
        case "liter", "liters", "litre", "litres", "l":
            return "l"
        case "clove", "cloves":
            return "clove"
        case "slice", "slices":
            return "slice"
        case "piece", "pieces":
            return "piece"
        default:
            return trimmed
        }
    }

    static func displayUnit(_ unit: String) -> String {
        unit.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func formatAmount(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        if value == 0 { return "" }
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
            .replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
    }

    static func exportText(items: [GroceryListItem], recipeNames: [String]) -> String {
        var lines = ["Grocery List"]
        if !recipeNames.isEmpty {
            lines.append("From: \(recipeNames.joined(separator: ", "))")
        }
        lines.append("")

        if items.isEmpty {
            lines.append("No ingredients yet.")
        } else {
            for item in items {
                let checkbox = item.isChecked ? "[x]" : "[ ]"
                let quantity = quantityText(for: item)
                let notes = item.notes.isEmpty ? "" : " (\(item.notes.joined(separator: ", ")))"
                lines.append("\(checkbox) \(quantity)\(item.name)\(notes)")
            }
        }

        return lines.joined(separator: "\n")
    }

    static func quantityText(for item: GroceryListItem) -> String {
        let amount = formatAmount(item.amount)
        if amount.isEmpty && item.unit.isEmpty {
            return ""
        }
        if amount.isEmpty {
            return "\(item.unit) "
        }
        if item.unit.isEmpty {
            return "\(amount) "
        }
        return "\(amount) \(item.unit) "
    }

    private static func isCombinable(amount: Double) -> Bool {
        amount.isFinite && amount > 0
    }

    private static func noteValues(_ notes: String?) -> [String] {
        guard let notes else { return [] }
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? [] : [trimmed]
    }

    private static func uniqued(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for value in values {
            let key = value.lowercased()
            if seen.insert(key).inserted {
                result.append(value)
            }
        }
        return result
    }
}
