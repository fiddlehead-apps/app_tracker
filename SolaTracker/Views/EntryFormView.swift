import SwiftData
import SwiftUI
import WidgetKit

/// What the user typed for one field; converted to an EntryValue on save.
struct FieldInput {
    var text = ""
    var number: Double?
    var numberText = ""
    /// Multiple choice: typed into "Add option" but not added yet. Saving adds it.
    var pendingOption = ""

    var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && number == nil }

    /// Typed something into a number field that isn't a number.
    var isInvalidNumber: Bool {
        !numberText.trimmingCharacters(in: .whitespaces).isEmpty && Fmt.parseNumber(numberText) == nil
    }
}

struct EntryFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let tracker: Tracker
    let entry: Entry?

    @State private var date: Date
    @State private var hasTime: Bool
    @State private var note: String
    @State private var inputs: [UUID: FieldInput]
    @State private var confirmDelete = false

    init(tracker: Tracker, entry: Entry?, day: Date?) {
        self.tracker = tracker
        self.entry = entry
        var inputs: [UUID: FieldInput] = [:]
        if let entry {
            _date = State(initialValue: entry.date)
            _hasTime = State(initialValue: entry.hasTime)
            _note = State(initialValue: entry.note)
            for field in tracker.sortedFields {
                if let v = entry.value(for: field) {
                    inputs[field.id] = FieldInput(text: v.text, number: v.number, numberText: Fmt.editable(v.number))
                }
            }
        } else {
            let isOtherDay = day.map { !Calendar.current.isDateInToday($0) } ?? false
            if let day, isOtherDay {
                _date = State(initialValue: Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day)
                _hasTime = State(initialValue: false)
            } else {
                _date = State(initialValue: Date())
                _hasTime = State(initialValue: true)
            }
            _note = State(initialValue: "")
            for field in tracker.sortedFields where field.hasDefault {
                switch field.kind {
                case .text, .choice, .multiChoice: inputs[field.id] = FieldInput(text: field.defaultText)
                default: inputs[field.id] = FieldInput(number: field.defaultNumber, numberText: Fmt.editable(field.defaultNumber))
                }
            }
        }
        _inputs = State(initialValue: inputs)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    Toggle("Include time", isOn: $hasTime.animation())
                    if hasTime {
                        HStack {
                            DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                            Button("Now") { date = Date() }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }
                } header: {
                    Text("When it happened")
                }

                ForEach(tracker.sortedFields) { field in
                    Section {
                        FieldInputView(field: field, input: binding(for: field), color: tracker.color)
                    } header: {
                        Text(field.name)
                    } footer: {
                        if field.kind == .number, inputs[field.id]?.isInvalidNumber == true {
                            Text("That's not a number.").foregroundStyle(.red)
                        }
                    }
                }

                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical)
                        .lineLimit(1...5)
                }

                if let entry {
                    Section {
                        LabeledContent("Logged") {
                            Text(entry.imported ? String(localized: "Imported") : entry.trackedAt.formatted(date: .abbreviated, time: .shortened))
                        }
                        Button("Delete entry", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(entry == nil ? tracker.name : String(localized: "Edit"))
            .navigationBarTitleDisplayMode(.inline)
            .tint(tracker.color)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(hasInvalidNumber)
                }
            }
            .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let entry { EntryFactory.delete(entry, in: context) }
                    dismiss()
                }
            }
        }
    }

    private var hasInvalidNumber: Bool {
        tracker.sortedFields.contains { $0.kind == .number && inputs[$0.id]?.isInvalidNumber == true }
    }

    private func binding(for field: TrackerField) -> Binding<FieldInput> {
        Binding(
            get: { inputs[field.id] ?? FieldInput() },
            set: { inputs[field.id] = $0 }
        )
    }

    private func save() {
        let target: Entry
        if let entry {
            target = entry
        } else {
            target = Entry()
            context.insert(target)
            target.tracker = tracker
        }
        target.hasTime = hasTime
        target.date = hasTime ? date : Calendar.current.startOfDay(for: date)
        target.note = note.trimmingCharacters(in: .whitespacesAndNewlines)

        for field in tracker.sortedFields {
            var input = inputs[field.id] ?? FieldInput()
            if field.kind == .number { input.number = Fmt.parseNumber(input.numberText) }
            if field.kind == .duration, input.number == 0 { input.number = nil }
            let existing = target.value(for: field)
            if input.isEmpty && input.pendingOption.trimmingCharacters(in: .whitespaces).isEmpty {
                if let existing { context.delete(existing) }
                continue
            }
            let value = existing ?? {
                let v = EntryValue()
                context.insert(v)
                v.entry = target
                v.field = field
                return v
            }()
            switch field.kind {
            case .text, .choice:
                value.text = input.text.trimmingCharacters(in: .whitespaces)
                value.number = nil
            case .multiChoice:
                let pending = input.pendingOption.trimmingCharacters(in: .whitespaces)
                let resolved = field.options.first { $0.lowercased() == pending.lowercased() } ?? pending
                let picked = MultiValue.split(input.text + "\n" + resolved)
                value.text = picked.joined(separator: "\n")
                value.number = nil
                // Options added while logging join the list for next time.
                let known = Set(field.options.map { $0.lowercased() })
                let added = picked.filter { !known.contains($0.lowercased()) }
                if !added.isEmpty { field.options += added }
            default:
                value.text = ""
                value.number = input.number
            }
        }
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        dismiss()
    }
}

struct FieldInputView: View {
    let field: TrackerField
    @Binding var input: FieldInput
    let color: Color
    @State private var suggestions: [String] = []
    /// Options typed in on this screen, shown as pills until saved.
    @State private var added: [String] = []

    var body: some View {
        switch field.kind {
        case .text:
            TextField(field.name, text: $input.text)
                .onAppear { suggestions = field.suggestions() }
            let q = input.text.trimmingCharacters(in: .whitespaces).lowercased()
            let filtered = suggestions.filter { q.isEmpty || $0.lowercased().contains(q) }
            if !filtered.isEmpty {
                FlowChips(items: filtered, selected: [input.text.trimmingCharacters(in: .whitespaces)]) { item in
                    input.text = item.lowercased() == q ? "" : item
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 0))
            }

        case .choice:
            if field.options.isEmpty {
                TextField(field.name, text: $input.text)
            } else {
                FlowChips(items: field.options, selected: [input.text], wrap: true) { option in
                    input.text = input.text == option ? "" : option
                }
                .padding(.vertical, 2)
            }

        case .multiChoice:
            let picked = MultiValue.split(input.text)
            let shown = MultiValue.split((field.options + added + picked).joined(separator: "\n"))
            if !shown.isEmpty {
                FlowChips(items: shown, selected: picked, wrap: true) { toggle($0) }
                    .padding(.vertical, 2)
            }
            HStack {
                TextField("Add option", text: $input.pendingOption)
                    .onSubmit(addOption)
                    .submitLabel(.done)
                Button("Add", action: addOption)
                    .disabled(input.pendingOption.trimmingCharacters(in: .whitespaces).isEmpty)
            }

        case .number:
            HStack {
                TextField("0", text: $input.numberText)
                    .keyboardType(.decimalPad)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(input.isInvalidNumber ? .red : .primary)
                if !field.unit.isEmpty {
                    Text(field.unit).foregroundStyle(.secondary)
                }
                if let step = stepSize {
                    Stepper("", onIncrement: { bump(step) }, onDecrement: { bump(-step) })
                        .labelsHidden()
                }
            }

        case .duration:
            DurationPicker(minutes: Binding(
                get: { input.number ?? 0 },
                set: { input.number = $0 }
            ))

        case .rating:
            RatingPicker(value: $input.number, color: color)

        case .toggle:
            Toggle(field.name, isOn: Binding(
                get: { (input.number ?? 0) >= 0.5 },
                set: { input.number = $0 ? 1 : 0 }
            ))
        }
    }

    private func toggle(_ option: String) {
        var picked = MultiValue.split(input.text)
        if let i = picked.firstIndex(where: { $0.lowercased() == option.lowercased() }) {
            picked.remove(at: i)
        } else {
            picked.append(option)
        }
        input.text = picked.joined(separator: "\n")
    }

    /// Adds a new option (or picks an existing one with that name) and selects it.
    private func addOption() {
        let t = input.pendingOption.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        input.pendingOption = ""
        let existing = (field.options + added).first { $0.lowercased() == t.lowercased() }
        if existing == nil { added.append(t) }
        let option = existing ?? t
        if !MultiValue.split(input.text).contains(where: { $0.lowercased() == option.lowercased() }) {
            toggle(option)
        }
    }

    /// A sensible +/- step: the default amount (e.g. 250 ml), otherwise 1.
    private var stepSize: Double? {
        if let d = field.defaultNumber, d > 0 { return d }
        return 1
    }

    private func bump(_ by: Double) {
        let current = Fmt.parseNumber(input.numberText) ?? 0
        let next = max(0, current + by)
        input.numberText = Fmt.editable(next)
        input.number = next
    }
}

struct DurationPicker: View {
    @Binding var minutes: Double

    var body: some View {
        let total = Int(minutes.rounded())
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Picker("Hours", selection: Binding(
                    get: { total / 60 },
                    set: { minutes = Double($0 * 60 + total % 60) }
                )) {
                    ForEach(0..<24, id: \.self) { Text(verbatim: "\($0) h").tag($0) }
                }
                Picker("Minutes", selection: Binding(
                    get: { total % 60 },
                    set: { minutes = Double((total / 60) * 60 + $0) }
                )) {
                    ForEach(0..<60, id: \.self) { Text(verbatim: "\($0) min").tag($0) }
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 120)
            .labelsHidden()
            HStack {
                ForEach([5, 10, 15, 30, 60], id: \.self) { m in
                    Button { minutes = Double(m) } label: {
                        Text(Fmt.duration(minutes: Double(m)))
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }
}

struct RatingPicker: View {
    @Binding var value: Double?
    let color: Color

    var body: some View {
        let current = Int((value ?? 0).rounded())
        HStack(spacing: 10) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    value = current == star ? nil : Double(star)
                } label: {
                    Image(systemName: star <= current ? "star.fill" : "star")
                        .font(.title2)
                        .foregroundStyle(star <= current ? color : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(star) stars"))
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
