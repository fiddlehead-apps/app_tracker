# SolaTrackerWidget

## Overview

The WidgetKit extension, Xcode target `SolaTrackerWidgetExtension`, embedded in the iPhone app (`SolaTracker.xcodeproj/project.pbxproj`).

- **Source.** The target compiles this folder, `Shared/` and [WatchSync](../WatchSync/README.md), from which it uses `Palette` (`fileSystemSynchronizedGroups` of the `SolaTrackerWidgetExtension` target).
- **Configuration.** Bundle id `$(BUNDLE_ID_PREFIX).tracker.widget`. The Info.plist (`Config/SolaTrackerWidget-Info.plist`) sets `AppGroupID` to `group.$(BUNDLE_ID_PREFIX).tracker`, and `Config/SolaTrackerWidget.entitlements` grants that group.

There are two widgets:

- **`TrackerWidget`** (small): one configurable tracker.
- **`OverviewWidget`** (medium): the first four visible trackers.

Both show today's count and a `+1` button. The widget code reads the shared SwiftData store through `Persistence.shared` (`Shared/Persistence.swift`). The `+1` button runs `LogTrackerIntent`, which is defined in `Shared/Intents.swift`, not in this folder.

## Interface

- `SolaTrackerWidget.swift:SolaTrackerWidgetBundle` (`@main`, `WidgetBundle`): contains `TrackerWidget()` and `OverviewWidget()`.
- `SolaTrackerWidget.swift:TrackerWidget`: `AppIntentConfiguration`.
  - kind `"SolaTracker"`
  - intent `SelectTrackerIntent`
  - provider `SingleProvider`
  - `.supportedFamilies([.systemSmall])`
- `SolaTrackerWidget.swift:OverviewWidget`: `StaticConfiguration`.
  - kind `"SolaTrackerOverview"`
  - provider `OverviewProvider`
  - `.supportedFamilies([.systemMedium])`
- `SolaTrackerWidget.swift:SelectTrackerIntent` (`WidgetConfigurationIntent`): `@Parameter(title: "Tracker") var tracker: TrackerEntity?`. `TrackerEntity` and its `TrackerQuery` are defined in `Shared/Intents.swift`.
- `SolaTrackerWidget.swift:SingleProvider` (`AppIntentTimelineProvider`), producing `SingleEntry(date, tracker: TrackerSnapshot?, hasAnyTracker)`:
  - `placeholder(in:)`
  - `snapshot(for:in:)`
  - `timeline(for:in:)`
- `SolaTrackerWidget.swift:OverviewProvider` (`TimelineProvider`), producing `OverviewEntry(date, trackers)`:
  - `placeholder(in:)`
  - `getSnapshot(in:completion:)`
  - `getTimeline(in:completion:)`
- `SolaTrackerWidget.swift:TrackerSnapshot`: `id`, `name`, `symbol`, `colorIndex`, `today`, `goal`.
  - `entity`: a `TrackerEntity`.
  - `color`: `Palette.color(colorIndex)`.
  - `placeholder`: sample data.
- `SolaTrackerWidget.swift:WidgetData.snapshots(ids:limit:)` (`@MainActor`):
  - Fetches `Tracker.visible` from `Persistence.shared.mainContext`.
  - With `ids`, keeps only those trackers. Without `ids`, takes the first `limit` (default 4).
  - Counts entries from `Day.start(Date())` up to `Day.tomorrow`.
- Views:
  - `SolaTrackerWidget.swift:SingleTrackerView`
  - `SolaTrackerWidget.swift:OverviewView`: a grid with two tiles per row.
  - `SolaTrackerWidget.swift:PlusButton`: `Button(intent: LogTrackerIntent(tracker: tracker.entity))`.
  - `SolaTrackerWidget.swift:EmptyWidgetView`
- Dependencies defined outside this folder:
  - `Shared/Intents.swift`: `LogTrackerIntent`, `TrackerEntity`.
  - `Shared/Models.swift`: `Tracker.visible`.
  - `Shared/Support.swift`: `Day`.
  - `Shared/Persistence.swift`: `Persistence`.
  - `WatchSync/Palette.swift`: `Palette`.

## Invariants

- **Each timeline has one entry and refreshes after midnight.** Both providers return a timeline with a single entry and the policy `.after(Day.tomorrow)` (`SolaTrackerWidget.swift:SingleProvider.timeline`, `SolaTrackerWidget.swift:OverviewProvider.getTimeline`).
- **Updates during the day depend on reloads from elsewhere.** The widget code does not call `WidgetCenter` itself; other code calls `WidgetCenter.shared.reloadAllTimelines()` after writing, for example:
  - `Shared/Intents.swift:LogTrackerIntent.perform`
  - `Shared/Support.swift:EntryFactory.quickLog`
  - `Shared/Support.swift:EntryFactory.delete`
  - `SolaTracker/WatchBridge.swift:WatchBridge.apply`

  New code that writes to the store must reload timelines the same way.
- **A configured tracker that disappears is not replaced.**
  - If the configured tracker is hidden or deleted, the small widget shows `EmptyWidgetView`. It never falls back to another tracker, so `+1` cannot log to an unexpected tracker.
  - `EmptyWidgetView` shows "Edit the widget to pick a tracker." when any visible tracker exists (`hasAnyTracker`, from `WidgetData.snapshots(limit: 1)`), and "Open Sola Tracker to create a tracker." otherwise (`SolaTrackerWidget.swift:EmptyWidgetView`). `OverviewView` shows the second text when there are no visible trackers.
  - Only an unconfigured widget uses the first visible tracker (`SolaTrackerWidget.swift:SingleProvider.entry`).
- **Hidden trackers never appear.** `WidgetData.snapshots` fetches only `Tracker.visible` (`SolaTrackerWidget.swift:WidgetData.snapshots`; `Shared/Models.swift:Tracker.visible`).
- **The overview shows at most four trackers.** They are the first visible trackers in list order (`SolaTrackerWidget.swift:WidgetData.snapshots`, default `limit: 4`).
- **Previews never read the store.** When `context.isPreview` is true, both providers return their placeholder (`SolaTrackerWidget.swift:SingleProvider.snapshot`, `SolaTrackerWidget.swift:OverviewProvider.getSnapshot`).
- **Store access is on the main actor.** It runs through `@MainActor` code: `WidgetData`, `SingleProvider.entry`, and the `Task { @MainActor in … }` in `OverviewProvider`.
- **The extension never syncs to iCloud itself.** `Persistence.canSync` is false when the bundle path ends in `.appex` (`Shared/Persistence.swift:Persistence.canSync`).
- **The kind strings are not used anywhere else.** `"SolaTracker"` and `"SolaTrackerOverview"` are each defined only once (`SolaTrackerWidget.swift:TrackerWidget`, `SolaTrackerWidget.swift:OverviewWidget`). No other code refers to them, because every reload is `reloadAllTimelines()` rather than a reload by kind.

## Side Effects

- **Store reads.** The SwiftData store in the App Group container is read through `Persistence.shared.mainContext` (`SolaTrackerWidget.swift:WidgetData.snapshots`). Nothing in this folder writes to the store.
- **`+1` writes through `Shared/`.** Tapping `+1` runs `LogTrackerIntent` (`SolaTrackerWidget.swift:PlusButton`). The intent's `perform` calls `EntryFactory.quickLog`, which inserts an entry, saves, and calls `WidgetCenter.shared.reloadAllTimelines()` (`Shared/Intents.swift:LogTrackerIntent.perform`, `Shared/Support.swift:EntryFactory.quickLog`).
- **UserDefaults.** `PrivacyInfo.xcprivacy` declares UserDefaults access with reasons `CA92.1` and `1C8F.1`.

## Verification

- Run: `./build.sh --sim` (compile check from the repo root; the project has no test target)
