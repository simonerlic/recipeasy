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
        previousItems: [GroceryListItem],
        excludingKeys: Set<String> = []
    ) -> [GroceryListItem] {
        let checkedKeys = Set(previousItems.filter(\.isChecked).map(\.mergeKey))
        return merge(ingredients).compactMap { item in
            guard !excludingKeys.contains(item.mergeKey) else { return nil }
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

    /// Formats grocery amounts the same way the servings scaler does:
    /// kitchen fractions for volume and imperial units, sensible decimals otherwise.
    static func formatAmount(_ value: Double, unit: String = "") -> String {
        guard value.isFinite else { return "" }
        if value == 0 { return "" }

        switch roundingStyle(for: unit) {
        case .fraction:
            return formatAsFraction(roundToFraction(value, denominator: 8))
        case .half:
            return formatDecimal(roundToNearest(value, increment: 0.5), maxFractionDigits: 1)
        case .metric:
            if abs(value) >= 10 {
                return formatDecimal(value.rounded(), maxFractionDigits: 0)
            }
            return formatDecimal(roundToNearest(value, increment: 0.1), maxFractionDigits: 1)
        case .decimal:
            return formatDecimal(roundToNearest(value, increment: 0.01), maxFractionDigits: 2)
        }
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
        let amount = formatAmount(item.amount, unit: item.unit)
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

    private enum RoundingStyle {
        case fraction
        case half
        case metric
        case decimal
    }

    private static func roundingStyle(for unit: String) -> RoundingStyle {
        switch normalizeUnit(unit) {
        case "cup", "tbsp", "tsp", "oz", "lb",
             "pint", "pints", "pt",
             "quart", "quarts", "qt",
             "gallon", "gallons", "gal":
            return .fraction
        case "g", "kg", "ml", "l":
            return .metric
        case "", "piece", "clove", "slice", "egg", "eggs",
             "can", "cans", "bunch", "head", "pinch":
            return .half
        default:
            return .decimal
        }
    }

    private static func roundToFraction(_ value: Double, denominator: Int) -> Double {
        let scaled = (value * Double(denominator)).rounded()
        return scaled / Double(denominator)
    }

    private static func roundToNearest(_ value: Double, increment: Double) -> Double {
        guard increment > 0 else { return value }
        return (value / increment).rounded() * increment
    }

    private static func formatAsFraction(_ value: Double) -> String {
        let sign = value < 0 ? "-" : ""
        let absolute = abs(value)
        let whole = Int(absolute.rounded(.towardZero))
        let remainder = absolute - Double(whole)

        if remainder < 0.001 {
            return "\(sign)\(whole)"
        }

        let eighths = Int((remainder * 8).rounded())
        if eighths == 8 {
            return "\(sign)\(whole + 1)"
        }
        if eighths == 0 {
            return "\(sign)\(whole)"
        }

        let fraction = simplifiedFraction(numerator: eighths, denominator: 8)
        if whole == 0 {
            return "\(sign)\(fraction)"
        }
        return "\(sign)\(whole) \(fraction)"
    }

    private static func simplifiedFraction(numerator: Int, denominator: Int) -> String {
        let divisor = gcd(numerator, denominator)
        return "\(numerator / divisor)/\(denominator / divisor)"
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        var x = abs(a)
        var y = abs(b)
        while y != 0 {
            let remainder = x % y
            x = y
            y = remainder
        }
        return max(x, 1)
    }

    private static func formatDecimal(_ value: Double, maxFractionDigits: Int) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        let formatted = String(format: "%.\(maxFractionDigits)f", value)
        return formatted.replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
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
