# SolaTracker (iPhone app)

## Overview

The iPhone app target of Sola Tracker. This folder holds:

- the `@main` app entry, which owns the SwiftData `ModelContainer` and swaps it when iCloud sync is turned on or off;
- the iPhone side of the Apple Watch connection (`WatchBridge`);
- CSV import and export;
- editable drafts of trackers and fields with value conversion;
- the built-in tracker templates;
- hidden-tracker helpers (biometric unlock, multi-tap gesture, privacy cover);
- debug-only demo data.

All screens are in [`./Views`](./Views/README.md).

The folder is a synchronized root group for the `SolaTracker` target only
(`SolaTracker.xcodeproj/project.pbxproj`). The SwiftData models, `Persistence`, `EntryFactory`
and formatting helpers come from `Shared/` (compiled into the app and the widget). The watch
payload types (`WatchContext`, `WatchEvent`, `WatchKeys`, `WatchCoding`) and `Palette` /
`PillPalette` come from `WatchSync/`. `Assets.xcassets`, `de.lproj`, `en.lproj` and
`PrivacyInfo.xcprivacy` are resources, not code.

## Interface

- Screens and components: [Views](./Views/README.md). `HomeView` is the root screen, plus the tracker detail, entry form, tracker/field editors, template gallery, Settings and shared components.
- `SolaTrackerApp.swift:SolaTrackerApp`: the `@main` `App`. Holds `@State container = Persistence.shared` and applies `.modelContainer(container)` to a `WindowGroup` showing `RootView`.
- `SolaTrackerApp.swift:RootView`: hosts `HomeView(refreshID:)` and reacts to scene-phase changes.
- `CSV.swift:CSV`:
  - `CSV.baseColumns`: `tracker, event_date, event_time, tracked_at, note`, followed by one column per field name.
  - `CSV.export(context:) -> String`.
  - `CSV.importCSV(_:context:) throws -> CSV.ImportResult`.
  - `CSV.parse(_:) -> [[String]]`.
  - `CSV.ImportResult`: `imported`, `duplicates`, `skipped`, `newTrackers`.
  - `CSV.ImportError`: `.unreadable`, `.noTrackerColumn`.
  - Formatters `CSV.dateFormatter`, `CSV.timeFormatter`, `CSV.isoFormatter`, `CSV.isoFormatterNoFraction`.
- `CSV.swift:CSVDocument`: a `FileDocument` (`.commaSeparatedText`) wrapping the CSV text for `.fileExporter`.
- `Drafts.swift:TrackerDraft`: an editable copy of a tracker.
  - Initializers: `init()`, `init(template:)`, `init(tracker:)`.
  - `isValid` and `validationIssue`.
  - `isHidden`: creates the tracker hidden; read only for new trackers.
  - `apply(to: Tracker?, in: ModelContext) -> Tracker`, marked `@discardableResult`.
- `Drafts.swift:FieldDraft`: an editable copy of a field.
  - Initializers: `init(name:kind:)`, `init(template:)`, `init(field:)`.
  - Derived values: `options`, `defaultNumber`, `defaultOptions`, `summary`.
  - Methods: `write(to:order:)`, `static convert(_:from:to:unit:)`, `addOption(_:)`, `toggleDefault(_:)`.
- `Drafts.swift:OptionDraft`: one choice option during editing. `original` keeps the text it had when the editor opened, so a rename can be carried over.
- `Templates.swift:Templates.all`: the built-in `TrackerTemplate`s (water, coffee, sleep, run, reading, spending and others).
- `Templates.swift:TrackerTemplate`: a template with an `id`, a `Category` (`health`, `fitness`, `mind`, `learning`, `everyday`) and a `summary`.
- `Templates.swift:FieldTemplate`: one field of a template.
- `Templates.swift:SymbolChoices.all`: the SF Symbols offered in the icon picker.
- `Hidden.swift:Unlock.run(reason:) async -> Unlock.Result` (`unlocked`, `cancelled`, `unavailable`): Face ID / Touch ID with the device passcode as fallback. `reason` defaults to "Show hidden trackers".
- `Hidden.swift:Tracker.setHidden(_:in:)`, `@MainActor`: hides or unhides a tracker. An unhidden tracker gets `order` one above the highest of all trackers, so it lands at the end of the list.
- `Hidden.swift:HiddenTrackersRow(action:)`: the "Hidden" row at the end of the tracker list, styled as a plain cell; VoiceOver label "Hidden trackers".
- `Hidden.swift:View.passcodeNeededAlert(_:)`: the one alert for a device without a passcode.
- `Hidden.swift:View.privacyCover(_:)`: covers the screen so hidden trackers don't show in the app switcher.
- `WatchBridge.swift:WatchBridge.shared` (`@MainActor`, `WCSessionDelegate`), with `start()`, `schedulePush()`, `pushContext()`, `makeContext() -> WatchContext` and `apply(_: WatchEvent)`.
- `DemoData.swift:DemoData.seedIfRequested(in:)`, `@MainActor`, `#if DEBUG` only: sample trackers for App Store screenshots.

## Invariants

- App lifecycle (`SolaTrackerApp.swift`):
  - When `Persistence.didReopen` fires, `container` is replaced and the whole view tree is rebuilt through `.id(ObjectIdentifier(container))`, so no screen keeps objects from the old store (`SolaTrackerApp.body`).
  - `RootView.refreshID` changes only when the app becomes `.active` after having been in `.background`, so lists re-query and pick up widget-logged entries and a new day (`RootView.body`).
- CSV export (`CSV.swift:CSV.export`):
  - Hidden trackers are left out entirely: field columns are built only from `Tracker.visible`, and the entry loop skips entries whose tracker is not in that set. Settings opens without Face ID, so the export must never contain hidden data (doc comment on `export`; also promised in the footers at `Views/SettingsView.swift` and `Views/HomeView.swift`).
  - If two fields of one tracker share a name, the second gets the column `"Name (2)"`.
  - Multiple-choice values are written as `"a; b"`.
  - Imported entries export an empty `tracked_at`.
  - Dates are `yyyy-MM-dd` and times `HH:mm` (`en_US_POSIX`); `tracked_at` is ISO 8601 with fractional seconds.
- CSV import (`CSV.swift:CSV.importCSV`):
  - Requires a `tracker` column and an `event_date` or `date` column, otherwise it throws `ImportError.noTrackerColumn`.
  - Trackers and fields are matched by name, ignoring case; missing ones are created. Only visible trackers (`Tracker.visible`) take part: a name that matches only a hidden tracker creates a new visible tracker, and import never writes into a hidden one.
  - Rows without a tracker name or a parseable date are counted as `skipped`.
  - Rows whose `dedupeKey` (tracker, date/time, `tracked_at`, sorted field values) already exists among the visible trackers' entries are counted as `duplicates` and not inserted. Hidden entries are never compared, so the summary can't reveal them.
  - New trackers get `order` values above the highest of all trackers, hidden ones included.
  - The kind of each new field is inferred from all its column's values (`inferKinds`): all numbers make `.number`, all yes/no words make `.toggle`, anything else `.text`.
  - Rows whose `tracked_at` is missing or can't be parsed as ISO 8601 get `imported = true` and `trackedAt = Date()`.
- `CSV.swift:CSV.parse`:
  - Strips a leading BOM and normalizes CRLF.
  - Uses `;` as the delimiter only when the first line contains `;` and no `,`.
  - Handles quoted fields and doubled quotes.
- Draft validity (`Drafts.swift:TrackerDraft.validationIssue`): the tracker name must be non-empty, every field must have a name, and field names must be unique ignoring case.
- `Drafts.swift:TrackerDraft.apply`:
  - Deletes every `TrackerField` of the tracker whose id is not an `existingID` of some draft field.
  - Writes field `order` from the draft order.
  - A new tracker gets `order = max(existing order) + 1`.
  - A new tracker's `isHidden` is set from the draft before the first save, so a tracker created on the hidden screen never reaches the list, widgets, the watch or iCloud as visible. For an existing tracker `isHidden` is ignored: editing never hides or unhides.
- `Drafts.swift:FieldDraft.write`:
  - For existing fields, renames options in stored values before converting types.
  - `unit` is kept only for `.number`, and `options` only for kinds with options.
  - Defaults are stored per kind: `.text` uses `defaultText`, `.choice` the first default option, `.multiChoice` all default options joined, numeric kinds `defaultNumber`.
- Type change (`Drafts.swift:FieldDraft.convert`):
  - Numeric to text formats the number.
  - Text to numeric parses it; ratings are clamped to 1...5, and toggles accept yes/no words and `>= 0.5`.
  - Multiple choice to another text kind joins the options with `", "`.
  - Values that don't convert keep their text.
- `Templates.swift:Templates.all` is a computed property, so template names are built in the current language each time it is read.
- `Hidden.swift:Unlock.run` returns `.unavailable` only when `canEvaluatePolicy(.deviceOwnerAuthentication)` fails with `LAError.passcodeNotSet`. Any other evaluation error, a cancel and a failed match all return `.cancelled`, which callers keep silent.
- `Hidden.swift:HiddenTrackersRow` never depends on the data: no count, no badge, the same look whether or not anything is hidden.
- Watch bridge (`WatchBridge.swift:WatchBridge`):
  - `start()` is idempotent: it returns early if the session's `delegate` is already set.
  - `pushContext()` sends only when the session is activated, the watch is paired and the watch app is installed.
  - `schedulePush()` coalesces saves into one push after 700 ms.
  - `makeContext()` includes only `Tracker.visible`, so hidden trackers never reach the watch.
- `WatchBridge.swift:WatchBridge.apply` (an event from the watch):
  - Upserts by `event.id`, so an event delivered twice updates the same entry.
  - A `deleted` event deletes the matching entry.
  - Events for unknown trackers are ignored.
  - Watch entries always have `hasTime = true`.
  - Only fields present in `event.values` change, and a value whose option `isNone` is deleted.
- `DemoData.swift:DemoData.seedIfRequested` runs only in DEBUG builds, only when `UserDefaults` `demoData` is true (launch argument `-demoData YES`), and only on an empty store. It uses `SeededRandom(seed: 42)`, so every run produces the same data.
- `README.md` files in this folder are not app resources: they are listed in the `membershipExceptions` for the `SolaTracker` target in `SolaTracker.xcodeproj/project.pbxproj` (currently `README.md` and `Views/README.md`). A new README in a subfolder needs its own entry there.

## Side Effects

- `SolaTrackerApp.swift:SolaTrackerApp.init`: calls `WatchBridge.shared.start()`. In DEBUG builds it also calls `DemoData.seedIfRequested(in: Persistence.shared.mainContext)`.
- `SolaTrackerApp.swift:SolaTrackerApp.body`: on `Persistence.didReopen` it replaces the container, reloads all widget timelines and calls `WatchBridge.shared.pushContext()`.
- `SolaTrackerApp.swift:RootView.body`:
  - On `.background`: reloads widget timelines.
  - On returning to `.active`: calls `WatchBridge.shared.pushContext()`.
  - On first appearance (`.task`): calls `Persistence.apply()`. It retries a pending iCloud deletion, and it reopens the store and posts `didReopen` whenever `wantsSync != isCloudEnabled`, for example after the CloudKit store failed to open at launch.
- `CSV.swift:CSV.importCSV`:
  - Inserts `Tracker`, `TrackerField`, `Entry` and `EntryValue` objects, and appends new options to `TrackerField.options`.
  - Then calls `context.save()` (which can throw) and reloads widget timelines.
- `CSV.swift:CSV.export` only reads the store.
- `Drafts.swift:TrackerDraft.apply`: inserts a new tracker (it never deletes one; that is `Views/HomeView.swift:HomeView.delete`), inserts and deletes fields, then saves and reloads widget timelines.
- `FieldDraft.write`, `renameOptions` and `convert` change `EntryValue.text` and `EntryValue.number` of existing entries in place; the change is persisted by `apply`'s save.
- `Hidden.swift:Tracker.setHidden`: sets `isHidden`, saves, reloads widget timelines and calls `WatchBridge.shared.pushContext()`.
- `Hidden.swift:Unlock.run`: shows the system biometric or passcode prompt (`LAContext.evaluatePolicy`).
- WatchConnectivity (`WatchBridge.swift`):
  - `start()` activates `WCSession.default` and adds a `ModelContext.didSave` observer that calls `schedulePush()`.
  - `pushContext()` calls `WCSession.updateApplicationContext`.
  - `apply(_:)` writes entries and values to `Persistence.shared.mainContext`, saves and reloads widget timelines.
  - In the delegate, a message with a reply handler is answered with a fresh context, and `sessionDidDeactivate` re-activates the session so it connects to a newly paired watch.
- `DemoData.swift:DemoData.seedIfRequested`: inserts six template trackers with 120 days of entries and saves.

## Verification

- Run: `./build.sh --sim` (compile check from the repo root; the project has no test target).
