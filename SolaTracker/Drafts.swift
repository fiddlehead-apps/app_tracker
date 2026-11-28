import Foundation
import SwiftData
import WidgetKit

/// Editable copy of a tracker, so Cancel throws changes away cleanly.
struct TrackerDraft {
    var name = ""
    var symbol = "circle.fill"
    var colorIndex = 0
    var logMode: LogMode = .form
    var goal = 0
    var templateKey = ""
    var fields: [FieldDraft] = []
    /// Creates the tracker hidden. Only used for new trackers, and set before the first
    /// save, so a tracker made on the hidden screen never reaches the list, widgets,
    /// the watch or iCloud as visible. Editing never changes a tracker's hidden state.
    var isHidden = false

    init() {}

    init(template t: TrackerTemplate) {
        name = t.name
        symbol = t.symbol
        colorIndex = t.colorIndex
        logMode = t.logMode
        goal = t.goal
        templateKey = t.id
        fields = t.fields.map(FieldDraft.init(template:))
    }

    init(tracker t: Tracker) {
        name = t.name
        symbol = t.symbol
        colorIndex = t.colorIndex
        logMode = t.logMode
        goal = t.dailyGoal
        templateKey = t.templateKey
        fields = t.sortedFields.map(FieldDraft.init(field:))
    }

    var isValid: Bool { validationIssue == nil }

    /// Why Save is disabled, if it is.
    var validationIssue: String? {
        if name.trimmingCharacters(in: .whitespaces).isEmpty {
            return String(localized: "Give the tracker a name to save it.")
        }
        if fields.contains(where: { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
            return String(localized: "Every field needs a name.")
        }
        var seen = Set<String>()
        for f in fields {
            let n = f.name.trimmingCharacters(in: .whitespaces)
            if !seen.insert(n.lowercased()).inserted {
                return String(localized: "Two fields are called “\(n)”. Give each field its own name.")
            }
        }
        return nil
    }

    /// Writes the draft into `tracker` (or a new tracker) and saves.
    @discardableResult
    func apply(to tracker: Tracker?, in context: ModelContext) -> Tracker {
        let target: Tracker
        if let tracker {
            target = tracker
        } else {
            let existing = (try? context.fetch(FetchDescriptor<Tracker>())) ?? []
            target = Tracker(name: name, order: (existing.map(\.order).max() ?? 0) + 1)
            target.isHidden = isHidden
            context.insert(target)
        }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.symbol = symbol
        target.colorIndex = colorIndex
        target.logMode = logMode
        target.dailyGoal = goal
        target.templateKey = templateKey

        let current = target.fields ?? []
        let keep = Set(fields.compactMap(\.existingID))
        for field in current where !keep.contains(field.id) {
            context.delete(field)
        }
        for (index, draft) in fields.enumerated() {
            let field: TrackerField
            if let id = draft.existingID, let found = current.first(where: { $0.id == id }) {
                field = found
            } else {
                field = TrackerField(name: draft.name, kind: draft.kind, order: index)
                context.insert(field)
                field.tracker = target
            }
            draft.write(to: field, order: index)
        }
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return target
    }
}

/// One choice option while editing. `original` is its text when the editor opened, so a
/// rename can be carried over to the default and to entries that already use it.
struct OptionDraft: Identifiable, Hashable {
    var id = UUID()
    var original: String?
    var text: String
}

struct FieldDraft: Identifiable, Hashable {
    var id = UUID()
    var existingID: UUID?
    var name = ""
    var kind: FieldKind = .text
    var unit = ""
    var optionItems: [OptionDraft] = []
    var defaultNumberText = ""
    /// Default of a text field.
    var defaultText = ""
    /// Default options of a choice (the first) or multiple-choice field, by option.
    var defaultOptionIDs: [UUID] = []
    var aggregate: Aggregate = .sum

    init(name: String, kind: FieldKind) {
        self.name = name
        self.kind = kind
        if kind == .rating { aggregate = .average }
    }

    init(template f: FieldTemplate) {
        name = f.name
        kind = f.kind
        unit = f.unit
        optionItems = f.options.map { OptionDraft(text: $0) }
        defaultNumberText = Fmt.editable(f.defaultNumber)
        setDefault(f.defaultText)
        aggregate = f.aggregate
    }

    init(field f: TrackerField) {
        existingID = f.id
        name = f.name
        kind = f.kind
        unit = f.unit
        optionItems = f.options.map { OptionDraft(original: $0, text: $0) }
        defaultNumberText = Fmt.editable(f.defaultNumber)
        setDefault(f.defaultText)
        aggregate = f.aggregate
    }

    /// Splits a stored default into the text default and the default options.
    private mutating func setDefault(_ stored: String) {
        if kind.hasOptions {
            defaultOptionIDs = MultiValue.split(stored).compactMap { d in
                optionItems.first { $0.text.lowercased() == d.lowercased() }?.id
            }
        } else {
            defaultText = stored
        }
    }

    var options: [String] {
        optionItems.map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var defaultNumber: Double? { Fmt.parseNumber(defaultNumberText) }

    /// The default options' texts, in option order.
    var defaultOptions: [String] {
        optionItems.filter { defaultOptionIDs.contains($0.id) }
            .map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var summary: String {
        var parts = [kind.label]
        if kind == .number, !unit.isEmpty { parts.append(unit) }
        if kind.hasOptions, !options.isEmpty { parts.append(options.prefix(3).joined(separator: ", ") + (options.count > 3 ? "…" : "")) }
        return parts.joined(separator: " · ")
    }

    func write(to field: TrackerField, order: Int) {
        let values = field.values ?? []
        if existingID != nil {
            // Renames first, while values still have the old type's format.
            if field.kind.hasOptions, kind.hasOptions { renameOptions(in: values) }
            Self.convert(values, from: field.kind, to: kind, unit: field.unit)
        }
        field.name = name.trimmingCharacters(in: .whitespaces)
        field.kind = kind
        field.unit = kind == .number ? unit.trimmingCharacters(in: .whitespaces) : ""
        field.options = kind.hasOptions ? MultiValue.split(options.joined(separator: "\n")) : []
        field.aggregate = aggregate
        field.order = order
        switch kind {
        case .text:
            field.defaultText = defaultText.trimmingCharacters(in: .whitespaces)
            field.defaultNumber = nil
        case .choice:
            field.defaultText = defaultOptions.first ?? ""
            field.defaultNumber = nil
        case .multiChoice:
            field.defaultText = MultiValue.join(defaultOptions)
            field.defaultNumber = nil
        case .number, .duration, .rating, .toggle:
            field.defaultText = ""
            field.defaultNumber = defaultNumber
        }
    }

    /// Carries renamed options over to the entries that use them.
    private func renameOptions(in values: [EntryValue]) {
        var renames: [String: String] = [:]
        for item in optionItems {
            let new = item.text.trimmingCharacters(in: .whitespaces)
            guard let old = item.original, !new.isEmpty, old != new else { continue }
            renames[old.lowercased()] = new
        }
        guard !renames.isEmpty else { return }
        for v in values {
            let parts = v.text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            let mapped = parts.map { renames[$0.lowercased()] ?? $0 }
            if mapped != parts { v.text = MultiValue.join(mapped) }
        }
    }

    /// Converts stored values when a field changes type, where they can be: "250" becomes
    /// the number 250, the number 4 becomes the text "4", several choices become "a, b" in
    /// a single-value field. Values that don't convert keep their text and are still shown.
    static func convert(_ values: [EntryValue], from old: FieldKind, to new: FieldKind, unit: String) {
        guard old != new else { return }
        for v in values {
            switch (old.isNumeric, new.isNumeric) {
            case (true, false):
                guard let n = v.number else { continue }
                v.text = switch old {
                case .rating: Fmt.number(n)
                default: EntryValue.format(n, kind: old, unit: unit)
                }
                v.number = nil
            case (false, true):
                let t = v.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let n = number(from: t, as: new) else { continue }
                v.number = n
                v.text = ""
            case (false, false):
                if old == .multiChoice { v.text = MultiValue.split(v.text).joined(separator: ", ") }
            case (true, true):
                guard let n = v.number else { continue }
                if new == .toggle { v.number = n >= 0.5 ? 1 : 0 }
                if new == .rating { v.number = max(1, min(5, n.rounded())) }
            }
        }
    }

    private static func number(from text: String, as kind: FieldKind) -> Double? {
        if kind == .toggle {
            let t = text.lowercased()
            if ["yes", "true", "y", "ja", String(localized: "Yes").lowercased()].contains(t) { return 1 }
            if ["no", "false", "n", "nein", String(localized: "No").lowercased()].contains(t) { return 0 }
            return Fmt.parseNumber(t).map { $0 >= 0.5 ? 1 : 0 }
        }
        guard let n = Fmt.parseNumber(text) else { return nil }
        return kind == .rating ? max(1, min(5, n.rounded())) : n
    }

    mutating func addOption(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !options.contains(where: { $0.lowercased() == t.lowercased() }) else { return }
        optionItems.append(OptionDraft(text: t))
    }

    mutating func toggleDefault(_ id: UUID) {
        if let i = defaultOptionIDs.firstIndex(of: id) {
            defaultOptionIDs.remove(at: i)
        } else {
            defaultOptionIDs.append(id)
        }
    }
}
