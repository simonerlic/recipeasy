//
//  RecipeScaler.swift
//  recipeasy
//
//  Pure scaling math for recipe servings. Stored ingredient amounts stay
//  unchanged; the UI displays scaled quantities.
//

import Foundation

enum RecipeScaler {
    static let defaultServings = 4
    static let minimumServings = 1
    static let maximumServings = 48

    static func clampedServings(_ servings: Int) -> Int {
        min(max(servings, minimumServings), maximumServings)
    }

    static func scaleFactor(baseServings: Int, targetServings: Int) -> Double {
        let base = max(baseServings, 1)
        let target = clampedServings(targetServings)
        return Double(target) / Double(base)
    }

    /// Amounts that are missing or non-positive are treated as non-numeric
    /// (for example "to taste") and left unchanged.
    static func isScalable(amount: Double) -> Bool {
        amount.isFinite && amount > 0
    }

    static func scaledAmount(_ amount: Double, factor: Double) -> Double {
        guard isScalable(amount: amount) else { return amount }
        guard factor.isFinite, factor > 0 else { return amount }
        return amount * factor
    }

    static func scaledAmount(_ amount: Double, baseServings: Int, targetServings: Int) -> Double {
        scaledAmount(amount, factor: scaleFactor(baseServings: baseServings, targetServings: targetServings))
    }

    static func displayAmount(
        _ amount: Double,
        unit: String,
        baseServings: Int,
        targetServings: Int
    ) -> String {
        let scaled = scaledAmount(amount, baseServings: baseServings, targetServings: targetServings)
        return formatAmount(scaled, unit: unit)
    }

    static func formatAmount(_ value: Double, unit: String = "") -> String {
        guard value.isFinite else { return "" }
        if value == 0 { return "0" }

        let style = roundingStyle(for: unit)
        switch style {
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

    // MARK: - Rounding

    private enum RoundingStyle {
        case fraction
        case half
        case metric
        case decimal
    }

    private static func roundingStyle(for unit: String) -> RoundingStyle {
        let normalized = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "cup", "cups", "c",
             "tbsp", "tbs", "tablespoon", "tablespoons",
             "tsp", "teaspoon", "teaspoons",
             "oz", "ounce", "ounces",
             "lb", "lbs", "pound", "pounds",
             "pint", "pints", "pt",
             "quart", "quarts", "qt",
             "gallon", "gallons", "gal":
            return .fraction
        case "g", "gram", "grams",
             "kg", "kilogram", "kilograms",
             "ml", "milliliter", "milliliters", "millilitre", "millilitres",
             "l", "liter", "liters", "litre", "litres":
            return .metric
        case "", "piece", "pieces", "clove", "cloves",
             "slice", "slices", "egg", "eggs",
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
}
