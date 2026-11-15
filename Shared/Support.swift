import Foundation
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Colors

extension Tracker {
    var color: Color { Palette.color(colorIndex) }
}

// MARK: - Formatting

enum Fmt {
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    static func duration(minutes: Double) -> String {
        let total = Int(minutes.rounded())
        if total == 0 { return "0 min" }
        return Duration.seconds(total * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    /// Accepts "1.5" and "1,5" as well as thousands separators: "1.000" (German),
    /// "1,000" (English), "1.234,5", "1,234.5", "1 000". With `grouping` off a single
    /// separator is always the decimal one (files, where "1.125" is one and an eighth).
    static func parseNumber(_ text: String, locale: Locale = .current, grouping: Bool = true) -> Double? {
        var t = text.filter { !$0.isWhitespace && $0 != "\u{2019}" && $0 != "'" }
        guard !t.isEmpty else { return nil }
        let dots = t.filter { $0 == "." }.count, commas = t.filter { $0 == "," }.count
        /// "1.234.567": groups of 1–3 digits, then exactly three. Anything else ("1,,5", "1.2.3") is a typo.
        func ungrouped(_ s: Substring, by sep: Character) -> String? {
            let groups = s.split(separator: sep, omittingEmptySubsequences: false)
            guard let first = groups.first?.filter(\.isNumber), (1...3).contains(first.count),
                  groups.dropFirst().allSatisfy({ $0.count == 3 && $0.allSatisfy(\.isNumber) }) else { return nil }
            return groups.joined()
        }
        if dots > 0 && commas > 0 {
            // The separator that comes last is the decimal one, and it may appear only once.
            let decimal: Character = t.lastIndex(of: ".")! > t.lastIndex(of: ",")! ? "." : ","
            let group: Character = decimal == "." ? "," : "."
            let parts = t.split(separator: decimal, omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[1].contains(group), let whole = ungrouped(parts[0], by: group) else { return nil }
            t = whole + "." + parts[1]
        } else if dots + commas > 1 {
            // "1.000.000": only thousands separators.
            guard let whole = ungrouped(Substring(t), by: dots > 0 ? "." : ",") else { return nil }
            t = whole
        } else if let sep = t.first(where: { $0 == "." || $0 == "," }) {
            // One separator: thousands if it's the locale's grouping separator and exactly
            // three digits follow ("1.000" in German), otherwise decimal ("1,5", "0.25").
            let parts = t.split(separator: sep, omittingEmptySubsequences: false)
            let before = parts.first?.filter(\.isNumber) ?? "", after = parts.last ?? ""
            let isGrouping = grouping && String(sep) == locale.groupingSeparator && String(sep) != locale.decimalSeparator
                && after.count == 3 && (1...3).contains(before.count) && before.first != "0"
            t = isGrouping ? t.filter { $0 != sep } : t.replacingOccurrences(of: String(sep), with: ".")
        }
        return Double(t)
    }

    /// Plain text for editing a number, using the user's decimal separator.
    static func editable(_ value: Double?) -> String {
        guard let value else { return "" }
        let s = value.formatted(.number.precision(.fractionLength(0...4)).grouping(.never))
        return s
    }
}

// MARK: - Days

enum Day {
    static var calendar: Calendar { Calendar.current }

    static func start(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    static func add(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: start(date)) ?? date
    }

    static func startOfWeek(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? start(date)
    }

    static func startOfMonth(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? start(date)
    }

    static var tomorrow: Date { add(1, to: Date()) }
}

extension Collection where Element == Entry {
    func countsByDay() -> [Date: Int] {
        var out: [Date: Int] = [:]
        for e in self { out[e.day, default: 0] += 1 }
        return out
    }
}

// MARK: - Logging

enum EntryFactory {
    /// Logs one entry right now, filling every field that has a default.
    @discardableResult
    static func quickLog(_ tracker: Tracker, in context: ModelContext, at date: Date = Date()) -> Entry {
        let entry = Entry(date: date, hasTime: true)
        context.insert(entry)
        entry.tracker = tracker
        for field in tracker.sortedFields where field.hasDefault {
            let value: EntryValue
            switch field.kind {
            case .text, .choice, .multiChoice: value = EntryValue(text: field.defaultText)
            default: value = EntryValue(number: field.defaultNumber)
            }
            context.insert(value)
            value.entry = entry
            value.field = field
        }
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return entry
    }

    static func delete(_ entry: Entry, in context: ModelContext) {
        context.delete(entry)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
