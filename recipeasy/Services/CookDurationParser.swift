//
//  CookDurationParser.swift
//  recipeasy
//
//  Finds cook-time phrases in step text so cook mode can offer a timer
//  only when a step actually needs one.
//

import Foundation

struct CookDurationMatch: Equatable, Identifiable {
    var id: String { "\(utf16Location):\(utf16Length):\(phrase)" }

    let phrase: String
    let utf16Location: Int
    let utf16Length: Int
    let lowerSeconds: Int
    let defaultSeconds: Int
    let isApproximate: Bool
    let isPerSide: Bool
    let isFallback: Bool
}

enum CookDurationParser {
    static func matches(in text: String) -> [CookDurationMatch] {
        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let rawMatches = durationRegex.matches(in: text, range: fullRange)

        var results: [CookDurationMatch] = []
        var occupied = IndexSet()

        for match in rawMatches {
            guard let parsed = parse(match: match, in: nsText) else { continue }
            let expanded = expandPhrase(parsed, in: nsText)
            let range = NSRange(location: expanded.utf16Location, length: expanded.utf16Length)
            if occupied.intersects(integersIn: range.location..<(range.location + range.length)) {
                continue
            }
            occupied.insert(integersIn: range.location..<(range.location + range.length))
            results.append(expanded)
        }

        return results.sorted { $0.utf16Location < $1.utf16Location }
    }

    /// Phrases found in the step text, or a single fallback timer when the
    /// text has no duration and the step stores `durationMinutes`.
    static func timers(
        stepDescription: String,
        notes: String?,
        durationMinutes: Int?
    ) -> (description: [CookDurationMatch], notes: [CookDurationMatch], fallback: CookDurationMatch?) {
        let descriptionMatches = matches(in: stepDescription)
        let noteMatches = notes.map { matches(in: $0) } ?? []
        if !descriptionMatches.isEmpty || !noteMatches.isEmpty {
            return (descriptionMatches, noteMatches, nil)
        }
        guard let durationMinutes, durationMinutes > 0 else {
            return ([], [], nil)
        }
        let seconds = durationMinutes * 60
        let fallback = CookDurationMatch(
            phrase: formattedDuration(seconds: seconds),
            utf16Location: 0,
            utf16Length: 0,
            lowerSeconds: seconds,
            defaultSeconds: seconds,
            isApproximate: false,
            isPerSide: false,
            isFallback: true
        )
        return ([], [], fallback)
    }

    static func formattedDuration(seconds: Int) -> String {
        let clamped = max(seconds, 0)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        if hours > 0 && minutes == 0 && secs == 0 {
            return hours == 1 ? "1 hour" : "\(hours) hours"
        }
        if hours > 0 {
            return "\(hours) hr \(minutes) min"
        }
        if minutes > 0 && secs == 0 {
            return minutes == 1 ? "1 min" : "\(minutes) min"
        }
        if minutes > 0 {
            return "\(minutes) min \(secs) sec"
        }
        return secs == 1 ? "1 sec" : "\(secs) sec"
    }

    static func shortStepSummary(_ text: String, limit: Int = 42) -> String {
        let collapsed = text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard collapsed.count > limit else { return collapsed }
        let end = collapsed.index(collapsed.startIndex, offsetBy: limit)
        let slice = collapsed[..<end]
        if let lastSpace = slice.lastIndex(of: " ") {
            return String(slice[..<lastSpace]) + "…"
        }
        return String(slice) + "…"
    }

    private static let durationRegex: NSRegularExpression = {
        let unit = "(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)"
        let number = "\\d+(?:\\.\\d+)?"
        let approx = "(?:about|around|approximately|approx\\.?|roughly|~)\\s*"
        let vague = "(?:a\\s+few|a\\s+couple(?:\\s+of)?|several)"
        let rangeSep = "\\s*(?:-|–|—|to)\\s*"
        let perSide = "(?:\\s+(?:per|each|a)\\s+side)?"

        let pattern = """
        (?ix)
        \\b
        (?:
            (?:\(approx))?
            \(vague)\\s+\(unit)
          |
            (?:\(approx))?
            (?:a\\s+)?half\\s+(?:an?\\s+)?hour
          |
            (?:\(approx))?
            an?\\s+(?:second|minute|hour)
          |
            (?:\(approx))?
            \(number)\\s*\(unit)(?:\\s*(?:and\\s+)?\(number)\\s*\(unit))?\(rangeSep)\(number)\\s*\(unit)(?:\\s*(?:and\\s+)?\(number)\\s*\(unit))?
          |
            (?:\(approx))?
            \(number)\(rangeSep)\(number)\\s*\(unit)
          |
            (?:\(approx))?
            \(number)\\s*-?\\s*\(unit)
            (?:\\s*(?:and\\s+)?\(number)\\s*\(unit))?
        )
        \(perSide)
        \\b
        """
        return try! NSRegularExpression(pattern: pattern, options: [])
    }()

    private static let cookingVerbs: Set<String> = [
        "simmer", "bake", "roast", "boil", "cook", "rest", "sear", "fry",
        "saute", "sauté", "grill", "broil", "steam", "poach", "marinate",
        "chill", "refrigerate", "proof", "rise", "heat", "warm", "cool",
        "soak", "brine", "smoke", "braise", "reduce", "toast", "stand",
        "sit", "microwave"
    ]

    private static func parse(match: NSTextCheckingResult, in text: NSString) -> CookDurationMatch? {
        let phrase = text.substring(with: match.range)
        let lowered = phrase.lowercased()
        let perSide = lowered.range(of: #"\b(?:per|each|a)\s+side\b"#, options: .regularExpression) != nil
        let approximate = lowered.range(
            of: #"\b(?:about|around|approximately|approx\.?|roughly|a few|a couple|several)\b|~"#,
            options: .regularExpression
        ) != nil

        guard let seconds = seconds(in: lowered) else { return nil }
        return CookDurationMatch(
            phrase: phrase,
            utf16Location: match.range.location,
            utf16Length: match.range.length,
            lowerSeconds: seconds.lower,
            defaultSeconds: seconds.upper,
            isApproximate: approximate,
            isPerSide: perSide,
            isFallback: false
        )
    }

    private static func seconds(in phrase: String) -> (lower: Int, upper: Int)? {
        let cleaned = phrase
            .replacingOccurrences(of: #"\s+(?:per|each|a)\s+side$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.range(of: #"\bhalf\s+(?:an?\s+)?hour\b"#, options: .regularExpression) != nil {
            return (30 * 60, 30 * 60)
        }

        if let vague = vagueSeconds(in: cleaned) {
            return vague
        }

        if cleaned.range(of: #"\ban?\s+hour\b"#, options: .regularExpression) != nil,
           cleaned.range(of: #"\d"#, options: .regularExpression) == nil {
            return (3600, 3600)
        }
        if cleaned.range(of: #"\ban?\s+minute\b"#, options: .regularExpression) != nil,
           cleaned.range(of: #"\d"#, options: .regularExpression) == nil {
            return (60, 60)
        }
        if cleaned.range(of: #"\ban?\s+second\b"#, options: .regularExpression) != nil,
           cleaned.range(of: #"\d"#, options: .regularExpression) == nil {
            return (1, 1)
        }

        let rangeSplit = cleaned.range(of: #"\s*(?:-|–|—|to)\s*"#, options: .regularExpression)
        if let rangeSplit, cleaned.range(of: #"\d"#, options: .regularExpression) != nil {
            let left = String(cleaned[..<rangeSplit.lowerBound])
            let right = String(cleaned[rangeSplit.upperBound...])
            let lowerParts = durationParts(in: left)
            let upperParts = durationParts(in: right)
            if !lowerParts.isEmpty && !upperParts.isEmpty {
                return ordered(lowerParts.reduce(0, +), upperParts.reduce(0, +))
            }
            // "25-30 min" keeps the unit only on the upper bound.
            if lowerParts.isEmpty,
               let lowerValue = firstGroups(#"(\d+(?:\.\d+)?)\s*$"#, in: left)?.first,
               let unit = firstGroups(#"(seconds?|secs?|minutes?|mins?|hours?|hrs?)"#, in: right)?.first,
               !upperParts.isEmpty {
                return ordered(seconds(value: lowerValue, unit: unit), upperParts.reduce(0, +))
            }
        }

        let sharedUnitRange = #"(\d+(?:\.\d+)?)\s*(?:-|–|—|to)\s*(\d+(?:\.\d+)?)\s*(seconds?|secs?|minutes?|mins?|hours?|hrs?)"#
        if let groups = firstGroups(sharedUnitRange, in: cleaned), groups.count == 3 {
            let lower = seconds(value: groups[0], unit: groups[2])
            let upper = seconds(value: groups[1], unit: groups[2])
            return ordered(lower, upper)
        }

        let parts = durationParts(in: cleaned)
        guard !parts.isEmpty else { return nil }
        let total = parts.reduce(0, +)
        return (total, total)
    }

    private static func vagueSeconds(in phrase: String) -> (lower: Int, upper: Int)? {
        let unit: Int
        if phrase.range(of: #"\bhours?|hrs?\b"#, options: .regularExpression) != nil {
            unit = 3600
        } else if phrase.range(of: #"\bminutes?|mins?\b"#, options: .regularExpression) != nil {
            unit = 60
        } else if phrase.range(of: #"\bseconds?|secs?\b"#, options: .regularExpression) != nil {
            unit = 1
        } else {
            return nil
        }

        if phrase.range(of: #"\ba\s+couple"#, options: .regularExpression) != nil {
            return (2 * unit, 2 * unit)
        }
        if phrase.range(of: #"\ba\s+few|\bfew\b"#, options: .regularExpression) != nil {
            // A few minutes is treated as 3 to 5, and the sheet defaults to the upper bound.
            if unit == 1 { return (10, 20) }
            return (3 * unit, 5 * unit)
        }
        if phrase.range(of: #"\bseveral\b"#, options: .regularExpression) != nil {
            if unit == 1 { return (20, 40) }
            return (4 * unit, 6 * unit)
        }
        return nil
    }

    private static func durationParts(in phrase: String) -> [Int] {
        let pattern = #"(\d+(?:\.\d+)?)\s*-?\s*(seconds?|secs?|minutes?|mins?|hours?|hrs?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let nsPhrase = phrase as NSString
        let matches = regex.matches(in: phrase, range: NSRange(location: 0, length: nsPhrase.length))
        return matches.compactMap { match in
            guard match.numberOfRanges == 3 else { return nil }
            let value = nsPhrase.substring(with: match.range(at: 1))
            let unit = nsPhrase.substring(with: match.range(at: 2))
            return seconds(value: value, unit: unit)
        }
    }

    private static func seconds(value: String, unit: String) -> Int {
        let amount = Double(value) ?? 0
        let lowered = unit.lowercased()
        let multiplier: Double
        if lowered.hasPrefix("h") {
            multiplier = 3600
        } else if lowered.hasPrefix("m") {
            multiplier = 60
        } else {
            multiplier = 1
        }
        return max(Int((amount * multiplier).rounded()), 0)
    }

    private static func ordered(_ first: Int, _ second: Int) -> (lower: Int, upper: Int) {
        (min(first, second), max(first, second))
    }

    private static func firstGroups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)) else {
            return nil
        }
        return (1..<match.numberOfRanges).map { nsText.substring(with: match.range(at: $0)) }
    }

    private static func expandPhrase(_ match: CookDurationMatch, in text: NSString) -> CookDurationMatch {
        var start = match.utf16Location
        let prefix = text.substring(to: start)
        let loweredPrefix = prefix.lowercased()

        if let forRange = loweredPrefix.range(of: #"\bfor\s+$"#, options: .regularExpression) {
            start -= loweredPrefix.distance(from: forRange.lowerBound, to: forRange.upperBound)
        }

        let beforeFor = text.substring(to: start)
        if let verbRange = beforeFor.range(of: #"\b([A-Za-z]+)\s+$"#, options: .regularExpression) {
            let verb = String(beforeFor[verbRange])
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if cookingVerbs.contains(verb) {
                let nsBefore = beforeFor as NSString
                let found = nsBefore.range(of: #"\b[A-Za-z]+\s+$"#, options: [.regularExpression, .caseInsensitive])
                if found.location != NSNotFound {
                    start = found.location
                }
            }
        }

        let length = match.utf16Location + match.utf16Length - start
        let phrase = text.substring(with: NSRange(location: start, length: length))
        return CookDurationMatch(
            phrase: phrase,
            utf16Location: start,
            utf16Length: length,
            lowerSeconds: match.lowerSeconds,
            defaultSeconds: match.defaultSeconds,
            isApproximate: match.isApproximate,
            isPerSide: match.isPerSide,
            isFallback: false
        )
    }
}
