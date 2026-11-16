# WatchSync

## Overview

Code compiled into three targets: the iPhone app (`SolaTracker`), the widget extension (`SolaTrackerWidgetExtension`) and the watchOS app (`SolaTrackerWatch`). It is a file-system-synchronized group in all three (`SolaTracker.xcodeproj/project.pbxproj`, group `WatchSync`, exception sets for each target). It holds two things.

- **The WatchConnectivity wire format** (`WatchPayload.swift`). These are the Codable types the iPhone and the watch exchange as JSON `Data` values inside WatchConnectivity dictionaries. iPhone to watch: `WatchContext`, which holds the trackers, their field options and today's entry ids. Watch to iPhone: `WatchEvent`, one logged entry.
- **The color palettes** (`Palette.swift`). The iPhone app and the watch app use both `Palette` and `PillPalette`; the widget uses only `Palette`.

Nothing in this directory sends or stores anything. The transport is in `SolaTrackerWatch/WatchStore.swift` on the watch (see [SolaTrackerWatch](../SolaTrackerWatch/README.md)) and in `SolaTracker/WatchBridge.swift` on the iPhone.

## Interface

### Wire format (`WatchPayload.swift`)

- `WatchPayload.swift:WatchKeys`: the dictionary keys used in WatchConnectivity payloads.
  - `WatchKeys.context = "context"`: the JSON-encoded `WatchContext`. The iPhone sends it with `updateApplicationContext` (`SolaTracker/WatchBridge.swift:WatchBridge.pushContext`) and in message replies (`SolaTracker/WatchBridge.swift:session(_:didReceiveMessage:replyHandler:)`).
  - `WatchKeys.event = "event"`: one JSON-encoded `WatchEvent`, sent from the watch by `sendMessage` or `transferUserInfo` (`SolaTrackerWatch/WatchStore.swift:WatchStore.send`).
  - `WatchKeys.requestContext = "requestContext"`: sent with the value `true` by `SolaTrackerWatch/WatchStore.swift:WatchStore.refresh`. The iPhone never reads this key. Its reply handler answers every message that has a reply handler with the current context (`SolaTracker/WatchBridge.swift:session(_:didReceiveMessage:replyHandler:)`).
- `WatchPayload.swift:WatchContext` (`Codable, Equatable`): `trackers: [WatchTracker]`, `generatedAt: Date`.
- `WatchPayload.swift:WatchTracker` (`Codable, Identifiable, Hashable`): `id: UUID`, `name`, `symbol` (SF Symbol name), `colorIndex: Int` (an index into `Palette`), `goal: Int`, `todayEntryIDs: [UUID]`, `fields: [WatchField]`.
- `WatchPayload.swift:WatchField` (`Codable, Identifiable, Hashable`): `id: UUID`, `name`, `options: [WatchOption]`, `defaultOption: WatchOption?`, `multiple: Bool?`, and the computed `allowsMultiple` (`multiple ?? false`).
- `WatchPayload.swift:WatchOption` (`Codable, Hashable, Identifiable`):
  - `label: String`: display text that the iPhone has already formatted.
  - `text: String = ""`
  - `number: Double? = nil`
  - `id`: the same as `label`.
  - `WatchOption.cleared`: an option whose `label` is empty.
  - `isNone`: true when `label.isEmpty`.
- `WatchPayload.swift:WatchEvent` (`Codable, Identifiable, Hashable`):
  - `id: UUID = UUID()`
  - `trackerID: UUID`
  - `date: Date`
  - `values: [String: WatchOption]`: keyed by the field's `id.uuidString`.
  - `deleted: Bool = false`
- `WatchPayload.swift:WatchCoding`:
  - `encode(_:) -> Data?`: `JSONEncoder` with default settings; returns `nil` on failure.
  - `decode(_:from: Any?) -> T?`: returns `nil` unless the value is `Data` that decodes.

### Colors (`Palette.swift`)

- `Palette.swift:Palette`: tracker colors.
  - `pairs`: 10 `(light, dark)` hex pairs.
  - `count`
  - `color(_ index: Int) -> Color`
- `Palette.swift:PillPalette`: value colors for pills and chart lines.
  - `pairs`: 20 `(light, dark)` hex pairs.
  - `index(for: String) -> Int`
  - `color(for: String) -> Color`
  - `onFill: Color`: text color on a filled pill.
- `Palette.swift:Color.init(hex: UInt32)`: on every platform.
- `Palette.swift:UIColor.init(hex: UInt32)`: only where UIKit is available and the platform is not watchOS (`#if canImport(UIKit) && !os(watchOS)`).

## Invariants

- **Context and event payloads are JSON `Data` under one key.** `WatchKeys.context` and `WatchKeys.event` carry `Data` produced by `WatchCoding.encode`, and `WatchCoding.decode` returns `nil` for anything else (`WatchPayload.swift:WatchCoding.decode`). Two values are not encoded this way: `WatchKeys.requestContext` carries the `Bool` `true`, and if encoding the context fails, the iPhone's reply carries an empty `Data()` (`SolaTracker/WatchBridge.swift`), which decodes to `nil`. Both ends use these helpers (`SolaTrackerWatch/WatchStore.swift`, `SolaTracker/WatchBridge.swift`), so a change to the encoding has to work on both.
- **The schema must stay backward compatible.** Payloads that are already stored or queued get decoded with the current types. Decode failures are silent, so incompatible data is lost without an error:
  - The watch decodes its persisted `"context"` and `"events"`. A failure gives `nil` (context) or `[]` (events) (`SolaTrackerWatch/WatchStore.swift:WatchStore.load`).
  - The iPhone drops any event it cannot decode (`SolaTracker/WatchBridge.swift:WatchBridge.receive`).
  - With synthesized Codable, only the Optional properties (`WatchField.defaultOption`, `WatchField.multiple`, `WatchOption.number`) may be missing from the JSON.
  - `WatchField.multiple` is Optional "so older payloads still decode" (`WatchPayload.swift:WatchField.multiple`).
  - Add new fields as Optionals.
- **The event `id` is the entry id.** The iPhone upserts an event by its `id`, so sending the same event again is safe (`WatchPayload.swift:WatchEvent`). The iPhone stores the event's `id` as the entry's `id` (`SolaTracker/WatchBridge.swift:WatchBridge.apply`).
- **`WatchEvent.values` keys are field UUID strings.** Fields missing from `values` are left untouched. A value whose `isNone` is true (such as `WatchOption.cleared`) clears that field (`WatchPayload.swift:WatchEvent.values`, `SolaTracker/WatchBridge.swift:WatchBridge.apply`).
- **`deleted == true` deletes.** The iPhone deletes the entry with that id (`SolaTracker/WatchBridge.swift:WatchBridge.apply`).
- **A multiple-choice value is one `WatchOption`.** Its `text` holds one pick per line (`WatchPayload.swift:WatchField.multiple`; built in `SolaTrackerWatch/SolaTrackerWatchApp.swift:MultiFieldPicker.toggle`).
- **`todayEntryIDs` lets the watch count today's entries without double-counting** the ones it logged itself (`WatchPayload.swift:WatchTracker.todayEntryIDs`; used in `SolaTrackerWatch/WatchStore.swift:WatchStore.todayCount`).
- **`WatchOption.id` is `label`.** Options in one field need unique labels to work as list identities. The iPhone removes duplicate labels when it builds options (`SolaTracker/WatchBridge.swift:WatchBridge.watchField`).
- **Tracker color indices wrap.** `Palette.color` wraps any `Int` index, including negative ones, into `0..<count` (`Palette.swift:Palette.color`).
- **The watch is always dark.** On watchOS, `Palette.color` and `PillPalette.color(for:)` always return the dark color (`Palette.swift:Palette.color`, `Palette.swift:PillPalette.dynamic`). On iOS they return a dynamic `UIColor` that follows `userInterfaceStyle`.
- **A value's pill color is stable.** `PillPalette.index(for:)` hashes the trimmed, lowercased text with FNV-1a, which gives the same color on every launch and device. Do not replace it with `hashValue` (`Palette.swift:PillPalette.index`).
- **Changing the palettes changes existing colors.** Trackers store a `colorIndex` (`WatchPayload.swift:WatchTracker.colorIndex`) that `Palette.color` takes modulo `count`: reordering or removing `Palette.pairs` recolors trackers, and appending does not change any index already in use. `PillPalette.index(for:)` returns the hash modulo `pairs.count`, so reordering or resizing `PillPalette.pairs` in any way recolors existing values.

## Side Effects

- None

## Verification

- Run: `./build.sh --sim` (compile check from the repo root; the project has no test target)
