# Sola Tracker (iOS, watchOS)

The app is called **Sola Tracker** in every language.

Count anything, with the details you care about. Native SwiftUI app, iOS 17+.

- **Trackers** with your own name, icon, color and **fields**: text (with suggestions from earlier entries), choice, multiple choice (options can be added while logging), number with unit (ml, km, €), duration, 1–5 rating, yes/no.
- **20 templates**: water, coffee, sleep, medication, alcohol, headache, sweets & snacks, workout, run, walk, yoga, meditation, mood, gratitude, journaling, reading, language practice, instrument practice, social media and spending.
- **+1 per tracker**: either logs instantly with default values (Undo / Details in the toast) or opens a form. Optional daily goal with progress ring and streak.
- **Detail view**: today / week / month / all-time, 15-week calendar heatmap (tap a day to filter, page back to earlier weeks), **timeline line charts** over 14 / 30 / 90 days for the entry count and every field (text and choice fields get one line per value, each value keeps its own color everywhere), entry list.
- **Hidden trackers**: touch and hold a tracker and choose Hide. Hidden trackers disappear from the tracker list, widgets, Shortcuts suggestions, the watch and CSV export. Hiding asks for Face ID, Touch ID or the device passcode. To see them, tap the Hidden row at the end of the tracker list and confirm with Face ID, Touch ID or the device passcode; without a device passcode, hidden trackers can't be opened or hidden; touch and hold one (or use the eye button in its detail view) to unhide it. Leaving the app locks them again.
- **Widgets**: small (pick a tracker) and medium (first four trackers), both with an interactive +1 button. The +1 action is also available in the Shortcuts app.
- **Apple Watch app**: tap +1 (or swipe a tracker to the right) and the current time is saved on the watch right away. Then optionally pick values per field from the last few values; the rest can be filled in later on the iPhone. Talks to the iPhone over WatchConnectivity, so it works without iCloud and queues entries while the phone is out of reach.
- **iCloud sync**, off until you turn it on in Settings: SwiftData mirrors the store to the private CloudKit database. The switch takes effect when Settings closes (the store is reopened with or without CloudKit and the view tree is rebuilt). Turning it off asks whether to keep or delete the data in iCloud; the device keeps everything either way. The widget always opens the store local-only; the app mirrors its changes.
- **CSV import/export**: one row per entry; import matches visible trackers by name and skips rows you already have; it never writes into hidden trackers.
- English and German.

## Setup

1. Team, bundle IDs and the iCloud switch live in `Config/Config.xcconfig` (IDs `eu.fiddlehead.sola.tracker`, `.widget`, `.watchkitapp`, App Group `group.eu.fiddlehead.sola.tracker`, iCloud container `iCloud.eu.fiddlehead.sola.tracker`). For your own copy, change `SOLA_TEAM` and `BUNDLE_ID_PREFIX` there, or override them in `../sola-local.xcconfig`, which every Sola app reads if it exists.
2. `SOLA_ICLOUD = NO` (default) builds without iCloud and push entitlements, so the free Personal Team can sign it; Settings then says the build can't sync. iCloud needs a paid team: put `SOLA_TEAM = <team>` and `SOLA_ICLOUD = YES` into `../sola-local.xcconfig` (or run `../build-sola-apps.sh --icloud tracker`). Xcode registers the App Group and the iCloud container on the first build with `-allowProvisioningUpdates`.
3. Open `SolaTracker.xcodeproj` and run on your iPhone.

To try the widget in the simulator without a team, sign ad hoc so the App Group entitlement is embedded (an unsigned widget can't resolve its configuration intent and stays a placeholder):

```bash
xcodebuild -project SolaTracker.xcodeproj -scheme SolaTracker -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath /tmp/solatracker-dd CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= build
```

Sync only works with a real Apple Account on a device or simulator that's signed in. For a TestFlight / App Store build, deploy the CloudKit schema to Production in the CloudKit Console first.

## Project layout

```
Config/             xcconfig, Info.plists, entitlements
Shared/             Code used by app and widget: SwiftData models, store, App Intents, helpers, strings
WatchSync/          Code used by app, widget and watch: colors, iPhone ↔ Watch message format
SolaTrackerWatch/   Apple Watch app
SolaTracker/        App: views, templates, CSV
SolaTrackerWidget/  Widget extension
scripts/            Localization helper
tools/              App icon generator
appstore/           App Store texts (metadata/), screenshots and release checklist (metadata.md)
fastlane/           Uploads the App Store texts and screenshots (fastlane metadata)
```

The code folders (`Shared/`, `WatchSync/`, `SolaTrackerWatch/`, `SolaTracker/`, `SolaTrackerWidget/`) are synchronized groups: new files in them are picked up by Xcode automatically. `Config/` is a plain group with explicit file references, and `scripts/`, `tools/`, `appstore/` and `fastlane/` are not part of the Xcode project. In the synchronized folders the exception is `README.md`: each one is listed in `membershipExceptions` in `SolaTracker.xcodeproj/project.pbxproj` so it isn't bundled into the apps. A new README in a synchronized folder needs an entry there too, or the app target fails with "Multiple commands produce …/README.md".

## Localization

UI text is written in English in the code. German translations live in `scripts/de.json`. After adding or changing UI text:

```bash
xcodebuild -project SolaTracker.xcodeproj -scheme SolaTracker -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/solatracker-dd CODE_SIGNING_ALLOWED=NO build
node scripts/gen-strings.js /tmp/solatracker-dd
```

The script lists any text that's missing a German translation.

## System Overview

Three Xcode targets share one SwiftData store and one wire format:

- **iPhone app** (`SolaTracker` target): compiles `SolaTracker/`, `Shared/` and `WatchSync/`. It owns the `ModelContainer`, which it swaps on `Persistence.didReopen` when iCloud sync is switched. It is the only process that mirrors the store to CloudKit, and it bridges the store to the watch (`SolaTracker/WatchBridge.swift`).
- **Widget extension** (`SolaTrackerWidgetExtension` target): compiles `SolaTrackerWidget/`, `Shared/` and `WatchSync/`. It reads the same store from the App Group container and logs through `Shared/Intents.swift:LogTrackerIntent`.
- **Watch app** (`SolaTrackerWatch` target): compiles `SolaTrackerWatch/` and `WatchSync/` only. It has no SwiftData store. It keeps the last `WatchContext` from the iPhone and its own `WatchEvent`s in `UserDefaults`, and it sends the events to the iPhone over WatchConnectivity.

`scripts/` (localization) and `tools/` (icon) are developer tools that are not compiled into any target. `Config/` holds xcconfig, Info.plists and entitlements; `appstore/` holds the App Store texts and screenshots, which `fastlane/Fastfile` uploads through the App Store Connect API (see `appstore/metadata.md`). Neither contains app code.

## Local Interface & Invariants

- `build.sh`: builds the app and installs it on an iPhone. Run `./build.sh --help` for usage.
  - Flags: none (Release build for the device, then install), `--no-install`, `--install-only`, `--sim` (Debug build for the generic iOS Simulator with `CODE_SIGNING_ALLOWED=NO`, a quick compile check), `--icloud` (adds `SOLA_ICLOUD=YES`), `-h`/`--help`.
  - Environment: `DEVICE_ID` (the iPhone to install on), `TEAM_ID` (passed as `SOLA_TEAM`), `BUILD_DIR` (default `/tmp/sola-build`).
  - Exit codes: `0` when every step succeeds; `1` when a step fails, `xcodebuild` is missing, no device is found, or `--install-only` finds no previous device build; `2` for an unknown argument, or for `--install-only` together with `--no-install`.
  - Invariants: `BUILD_DIR` stays out of `~/Documents`, because iCloud file attributes break code signing (comment on `OUT`). Unless `DEVICE_ID` is set, `find_device` picks a device only when `devicectl` lists exactly one physical, paired iOS device. It doesn't check that the device is connected, so an offline paired iPhone still counts.
  - Side effects: writes DerivedData to `$BUILD_DIR/tracker-device` or `$BUILD_DIR/tracker-sim` and logs to `$BUILD_DIR/tracker-*.log`. The device build passes `-allowProvisioningUpdates`, so Xcode may register App IDs and profiles with the signing team. Installs with `xcrun devicectl device install app`.

## Subdirectories & System Boundaries

- SolaTracker: [./SolaTracker/README.md](./SolaTracker/README.md). The iPhone app: the `@main` entry and container swap, `WatchBridge` (the iPhone side of WatchConnectivity), CSV import/export, tracker and field drafts with value conversion, templates, hidden-tracker unlock and privacy cover, DEBUG demo data.
  - Views: [./SolaTracker/Views/README.md](./SolaTracker/Views/README.md). All SwiftUI screens. `HomeView` owns navigation, the single sheet, the undo toast and hidden-tracker lock/unlock.
- Shared: [./Shared/README.md](./Shared/README.md). Code compiled into the app and the widget: the SwiftData schema (`Tracker`, `TrackerField`, `Entry`, `EntryValue`), `Persistence` (the App Group store with opt-in CloudKit), the App Intents (`TrackerEntity`, `TrackerQuery`, `LogTrackerIntent`), and `Fmt` / `Day` / `EntryFactory`.
- WatchSync: [./WatchSync/README.md](./WatchSync/README.md). Code compiled into all three targets: the Codable iPhone ↔ watch payloads (`WatchKeys`, `WatchContext`, `WatchTracker`, `WatchField`, `WatchOption`, `WatchEvent`, `WatchCoding`) and the color palettes (`Palette`, `PillPalette`). It performs no I/O.
- SolaTrackerWatch: [./SolaTrackerWatch/README.md](./SolaTrackerWatch/README.md). The watchOS app: `WatchStore` (context and event cache in `UserDefaults`, `sendMessage` / `transferUserInfo`) and the tracker list, +1 and field-picker views.
- SolaTrackerWidget: [./SolaTrackerWidget/README.md](./SolaTrackerWidget/README.md). WidgetKit: a small configurable `TrackerWidget` and a medium `OverviewWidget`, both read-only on the store, with +1 through `LogTrackerIntent`.
- scripts: [./scripts/README.md](./scripts/README.md). `gen-strings.js` regenerates the en/de `Localizable.strings` in `Shared/` and `SolaTrackerWatch/` from the build's `*.stringsdata` and `scripts/de.json`.
- tools: [./tools/README.md](./tools/README.md). `make_icon.py` (Pillow) renders the 1024 px app icon for the iPhone and the watch.

## Global Invariants

- **One store, one schema.** The app and the widget open the same `SolaTracker.store` in the App Group container (`Shared/Persistence.swift:Persistence.storeURL`). The models follow CloudKit's SwiftData rules: every attribute has a default, every relationship is optional with an inverse, and nothing is unique (`Shared/Models.swift` header). Keep these rules when you change the schema.
- **Only the app syncs.** `Persistence.canSync` is false inside an `.appex`, so the widget always opens the store local-only. Only `Persistence.apply()` replaces `Persistence.shared`, so read the container on each use instead of caching it.
- **Writers reload widgets.** The widgets refresh on their own only after midnight (`.after(Day.tomorrow)`). Every store write calls `WidgetCenter.shared.reloadAllTimelines()` after saving: `EntryFactory`, `LogTrackerIntent`, `TrackerDraft.apply`, `CSV.importCSV`, `Tracker.setHidden`, `WatchBridge.apply`, `EntryFormView.save`, `HomeView.delete` and `ReorderView`. The only exception is the final entry save in the DEBUG-only `DemoData.seedIfRequested`, which runs at launch; its trackers are created through `TrackerDraft.apply`, which does reload. New write paths must reload too.
- **Hidden trackers stay hidden** from the tracker list, widgets (`Tracker.visible`), Shortcuts suggestions (`TrackerQuery.suggestedEntities`, `defaultResult`), the watch (`WatchBridge.makeContext`), the reorder list and the CSV export (`SolaTracker/CSV.swift:CSV.export` skips their columns and entries). They show only after `Unlock.run()` returns `.unlocked` (tapped from the Hidden row), and the app locks them again when it goes to the background. Writes are not blocked: a hidden tracker already picked in a Shortcut still resolves through `TrackerQuery.entities(for:)` and can be logged, and `WatchBridge.apply` writes events without checking `isHidden`.
- **The watch wire format stays backward compatible.** Stored and queued payloads are decoded with the current types, and failures are silent. Add new payload fields as Optionals. The iPhone upserts each `WatchEvent` by its `id` (the entry id), and `deleted == true` deletes the entry.
- **Multiple-choice values** are stored as newline-separated text on the iPhone (`MultiValue`) and in `WatchOption.text` on the watch.
- **Colors are positional.** Tracker colors are indices into `Palette.pairs` (taken modulo its size), and value colors are FNV-1a hashes modulo the size of `PillPalette.pairs`. Reordering or removing `Palette` colors recolors trackers, and appending does not change any index already in use. Any reorder or resize of `PillPalette` recolors values.
- **Localization is generated.** `Shared/*.lproj` and `SolaTrackerWatch/*.lproj` `Localizable.strings` are output of `scripts/gen-strings.js`. Edit `scripts/de.json` instead.
- **READMEs are not resources.** Every `README.md` inside a synchronized folder is excluded through `membershipExceptions` in `project.pbxproj`.

## Global Side Effects

- **SwiftData store**: `SolaTracker.store` in the App Group `group.$(BUNDLE_ID_PREFIX).tracker`, written by the app and by the widget's `LogTrackerIntent`.
- **App Group UserDefaults**: `"iCloudSync"` and `"iCloudDeleteRequested"` (`Persistence`).
- **CloudKit** (only when built with `SOLA_ICLOUD = YES` and sync is turned on): SwiftData mirrors the store to the private database of `iCloud.$(BUNDLE_ID_PREFIX).tracker`. Turning sync off with "delete" removes the zone `com.apple.coredata.cloudkit.zone`.
- **WatchConnectivity**: the iPhone sends `updateApplicationContext` with `WatchKeys.context` and answers messages. The watch sends `sendMessage` / `transferUserInfo` with `WatchKeys.event`, or `requestContext`.
- **Watch UserDefaults.standard**: `"context"`, `"events"`, `"unsent"`.
- **WidgetKit**: `reloadAllTimelines()` after writes.
- **System prompts**: Face ID / Touch ID / passcode (`Unlock.run`). File import and export through the document picker.
- **Developer tools**: `build.sh` writes to `$BUILD_DIR` and installs on a device. `scripts/gen-strings.js` overwrites the four `Localizable.strings` files, and `tools/make_icon.py` overwrites both `AppIcon.png` files.

## System Verification

There is no test target. The compile check builds all three targets (the watch app and the widget are dependencies of the app):

- Run: `./build.sh --sim`
