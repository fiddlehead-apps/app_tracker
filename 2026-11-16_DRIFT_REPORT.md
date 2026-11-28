# EGM Drift Report — 2026-11-16

Scope: the 9 contracts written or changed by `egm-bootstrap` on 2026-11-16. Four independent read-only checkers compared each contract with the current source. This report lists only the differences. "Doc claims" are statements that are wrong. "Not covered" lists code the contract does not describe. Every finding is left for you to triage; no contract or source file has been changed.

**Status (later on 2026-11-16):**

- **Fixed:** the CSV export bug, in `SolaTracker/CSV.swift`.
- **Corrected in the READMEs:** every "Doc claims not matching code" item.
- **Not documented:** a few "Not covered" items were added to the READMEs; the rest are still open for triage.

## Code bug found (not doc drift)

- **Hidden trackers leak into the CSV export.** `SolaTracker/CSV.swift:36` fetches every `Entry` with no `isHidden` filter. Every entry of a hidden tracker therefore becomes a row with the tracker name, `event_date`, `event_time`, `tracked_at` and `note`. Only the field columns stay empty, because `columnOf` is built from `Tracker.visible` (`CSV.swift:17`). Four places say these entries are not exported:
  - the doc comment at `CSV.swift:15`;
  - the Settings footer at `Views/SettingsView.swift:48`;
  - the hidden-trackers footer at `Views/HomeView.swift:231` ("…or in CSV exports");
  - the root README feature list, line 11.

## SolaTracker/Views/README.md

- Doc claims not matching code
  - Line 66, "five taps within 1200 ms": `MultiTap` restarts its timer on every tap (`Hidden.swift:38-52`), so 1200 ms is the longest allowed gap between two taps, not the total time for all five.
  - Line 67: `lockHidden()` returns early when no hidden route is open (`HomeView.swift:134`). `sheet` and `toast` are cleared only when a hidden route was found (`:135-137`), not every time the app goes to the background.
  - Line 84: the "All others" rename checks only the top-five series (`TimelineSection.swift:79`). A real value named "Other" ranked 6th or lower is merged into a remainder line that is still called "Other".
  - Line 53: the Details and Undo buttons appear only when `toast.entry != nil`. Details also needs a tracker that has fields (`Components.swift:24-27`).
  - Line 65, "all sheets go through `HomeView.sheet`": Settings also presents the system `.fileExporter` and `.fileImporter` (`SettingsView.swift:87-93`).
- Not covered
  - `unlockHidden` clears `sheet` and `toast` before it pushes `.hidden` (`HomeView.swift:127-129`).
  - Hide asks for confirmation first with "Hide this tracker?" (`HomeView.swift:224, 245-254`).
  - Closing Settings runs `Persistence.apply()`, which can delete the CloudKit zone over the network (`SettingsView.swift:95`, `Shared/Persistence.swift:63-72`). Line 110 mentions only that the store is reopened.

## SolaTracker/README.md

- Doc claims not matching code
  - Line 124: `TrackerDraft.apply` only ever inserts a tracker. The only things it deletes are fields (`Drafts.swift:63-67, 77-79`).
  - Line 76: rows whose `tracked_at` can't be parsed also get `imported = true` and `trackedAt = Date()`, not only rows without one (`CSV.swift:146, 176-177`).
  - Line 65: the known-discrepancy note lists two places that promise hidden trackers are excluded. It misses the third one at `Views/HomeView.swift:231`.
  - Line 119: `Persistence.apply()` also reopens the store and posts `didReopen` whenever `wantsSync != isCloudEnabled` (`Shared/Persistence.swift:59-62`), not only to retry a pending deletion.
- Not covered
  - The WatchConnectivity paths that write to the store:
    - `didReceiveMessage` without a reply handler, and `didReceiveUserInfo`, both decode an event and call `apply` (`WatchBridge.swift:188-190, 202-209`).
    - The reply path applies the incoming event before it replies (`:195-198`).
    - `activationDidCompleteWith` and `sessionWatchStateDidChange` call `pushContext()` (`:173-175, 184-186`).
  - The rules `makeContext` uses to build each field's options (`WatchBridge.swift:52-56, 64-103`):
    - Text fields offer up to 8 recent values as suggestions; number and duration fields offer up to 8 recent numbers.
    - Duration fields add the presets 5/10/15/30/45/60/90 when there are fewer than 4 options.
    - Ratings offer 1–5 and yes/no fields offer 1 and 0.
    - A multiple-choice default is sent as one combined option and is not added to the options.
  - CSV import details:
    - `time` is accepted as an alias for `event_time` (`CSV.swift:102`).
    - Field column headers get their first letter capitalised (`:107`).
    - Trackers are matched against all trackers, hidden ones included (`:111, 127`).
    - A new tracker gets the symbol `"number"` and a color index derived from the tracker count (`:130`).
    - Yes/no values `1/true/yes/ja/y` import as 1 and anything else as 0 (`:191`).
    - Numbers that don't parse are dropped (`:193`).
  - Converting from one numeric field type to another (`Drafts.swift:242-245`): to yes/no gives 1 when the value is `>= 0.5`, otherwise 0; to rating rounds and clamps to 1–5.
  - Rating fields default to `aggregate = .average` (`Drafts.swift:122`).

## Shared/README.md

- Doc claims not matching code
  - No direct contradiction. All symbols, keys, Info.plist keys and exception sets match.
- Not covered
  - Line 165 says not to keep a copy of the container. `SolaTrackerApp` deliberately keeps one in `@State` and swaps it on `didReopen` (`SolaTracker/SolaTrackerApp.swift:8, 22-23`), and the doc doesn't mention this exception.
  - If opening the CloudKit store fails while `wantsSync` is true, every later `apply()` reopens the store and posts `didReopen` again (`Persistence.swift:59-61, 103-112`).
  - `apply()` has no guard against a deletion that is already running, so calling it again can start a second `deleteFromICloud()` (`Persistence.swift:63-71`).
  - The return values of `accountProblem()` are not described (`Persistence.swift:80-86`).
  - Helper behaviour that isn't described:
    - `Fmt.duration` returns the unlocalised `"0 min"` (`Support.swift:21-22`).
    - `Fmt.editable` takes a `Double?` and allows up to 4 decimal places (`:65-68`).
    - `Fmt.parseNumber` decides between thousands and decimal separators with specific rules (`:31-59`).
  - `EntryValue.display(as:)` has no fallback to a leftover number for `.text` and `.choice` fields (`Models.swift:259`).
  - `TrackerField.suggestions` trims values, removes duplicates ignoring case, and sorts by date (`Models.swift:185-189`).
  - The computed properties `logMode`, `kind`, `aggregate` and `options` have setters (`Models.swift:126, 162, 167, 172`).
  - When the tracker is found, `LogTrackerIntent.perform` reloads widget timelines twice: once in `quickLog` and once in `perform`. A fetch error propagates out of `perform` (`Intents.swift:72-75`).
  - `TrackerQuery.entities(for:)` returns trackers sorted by `order`, not in the order of the requested IDs (`Intents.swift:32, 49`).
  - Initialisers, protocol conformances and the intent description are not listed (`Models.swift:7-10, 73-75, 84-86, 115, 153, 233`; `Intents.swift:7-22, 56, 63`).

## WatchSync/README.md

- Doc claims not matching code
  - Line 56, "Every payload stores its value as `Data`": the `requestContext` message carries the `Bool` `true` (`SolaTrackerWatch/WatchStore.swift:91`). If encoding fails, the iPhone replies with an empty `Data()` (`SolaTracker/WatchBridge.swift:198`).
  - Line 72, "`index(for:) % pairs.count`": the modulo is already applied inside `index(for:)` (`Palette.swift:73, 77`).
  - Line 8 says the app, the widget and the watch all use both palettes. The widget uses only `Palette`, not `PillPalette` (`SolaTrackerWidget/SolaTrackerWidget.swift:25`).
- Not covered
  - `PillPalette.onFill` is `.black` on watchOS and `.systemBackground` elsewhere (`Palette.swift:81-87`).
  - The reply path also drops events it can't decode (`WatchBridge.swift:195-198`).
  - A non-deleted event for an unknown tracker is dropped. A deleted event deletes by `id` without checking the tracker (`WatchBridge.swift:123-129`).
  - The iPhone stores a `WatchOption`'s `text` for textual fields and its `number` for numeric ones. `label` is never stored (`WatchBridge.swift:158-165`).
  - The default values of `WatchContext` and of `WatchEvent.values` are not listed (`WatchPayload.swift:14-15, 62`).

## SolaTrackerWatch/README.md

- Doc claims not matching code
  - Lines 74–75 describe how `unsent` reaches `UserDefaults`, and that description is inaccurate.
    - The activation callback never checks `activationState` or `error` (`WatchStore.swift:184-192`).
    - If activation fails, `flushUnsent()` puts the ids back into `unsent`, and the `save()` that follows writes them (`:102-104, 122-128, 179`).
    - An encoding failure while the session is active also lands in `unsent`, and any later `save()` writes it.
- Not covered
  - `load()` runs in `WatchStore.init`, before `start()` (`WatchStore.swift:27-30`).
  - `refresh()` has no error handler (`:96`).
  - The DEBUG demo context bypasses `apply` and is never written to the `"context"` key (`:145`).
  - View texts and behaviour that aren't described: the count/goal line, the "Logged on this watch today" heading, the summary of earlier entries, Delete dismissing the editor, the `.navigationLink` picker style and the empty-state texts (`SolaTrackerWatchApp.swift:35-37, 58, 112-200, 232-291`).
  - `MultiFieldPicker` matches picks by `text`, not by `label`. This is harmless today, because the iPhone sends `label == text` (`WatchBridge.swift:83-84`).
  - The use of `Palette` and `PillPalette` is not listed.

## SolaTrackerWidget/README.md

- Doc claims not matching code
  - Line 70: `hasAnyTracker` means that any visible tracker exists, not that other visible trackers exist (`SolaTrackerWidget.swift:80, 84`).
- Not covered
  - `OverviewView` shows `EmptyWidgetView(hasAnyTracker: false)` when there are no trackers (`:186-187`).
  - `timeline(for:in:)` has no `isPreview` check (`:74-76`).
  - `snapshots(ids:)` ignores `limit` (`:35`).
  - The intent, widget and accessibility strings are not documented (`:51-52, 94-95, 126, 176-177, 239`).
  - Not documented: the goal display rules (`:111-115, 213`) and the four-item `OverviewProvider.placeholder` (`:148-155`).

## scripts/README.md

- Not covered
  - A bad DerivedData path, or one with no `*.stringsdata` files, makes the script throw an uncaught exception and exit non-zero before it writes anything (`gen-strings.js:7, 11`).

## tools/README.md

- Not covered
  - `Pen.spiral` caps `turns` at 4, and `left=True` mirrors the spiral (`make_icon.py:62, 66`).
  - The output directories must already exist (`:96`).
  - `ROOT` comes from `__file__`, so the working directory doesn't matter. The "From the repository root" in the Verification step is unnecessary (`:12`).

## README.md (root)

- Doc claims not matching code
  - Line 45: only the five code folders are synchronized groups. `Config/` is a plain group, and `scripts/` and `tools/` aren't in the project at all (`project.pbxproj:128-172, 222-234`).
  - The Project layout block leaves out `appstore/`.
  - `build.sh` (line 74): `find_device` checks that the device is paired, not that it is connected (`build.sh:96-99`).
  - `build.sh` (line 73): exit code 1 also happens on `--install-only` without a previous build (`:113-118`) and on a failed `cd` (`:27`).
  - Line 96: appending to `Palette` doesn't recolor trackers, because `colorIndex` is taken modulo `count` (`Palette.swift:25`). Only reordering or removing colors does. For `PillPalette`, any resize recolors values.
  - Line 93, the CSV gap: the leaked rows also contain `tracked_at`, and the note misses the third claim at `HomeView.swift:231`.
  - Line 92: `DemoData` is only a partial exception. Its trackers are created through `TrackerDraft.apply`, which reloads (`DemoData.swift:18`); only its final entry save doesn't (`:60`).
  - Feature list, line 11 (human-written): it says hidden trackers disappear from the CSV export. See the code bug at the top.
- Not covered
  - Widget reloads that don't follow a store write: when the app goes to the background and after `didReopen` (`SolaTrackerApp.swift:22-25, 43-45`).
  - The triggers for pushing context to the watch: every save (debounced by 700 ms), `setHidden`, returning to the foreground, `didReopen`, session activation and watch-state changes.
  - Where hidden trackers aren't filtered:
    - `TrackerQuery.entities(for:)` doesn't filter them, so a hidden tracker already picked in a Shortcut can still be logged.
    - `WatchBridge.apply` writes events for hidden trackers.
  - `TrackerQuery.defaultResult` and the Settings `trackers` query do filter hidden trackers; the README doesn't mention either.
  - Store fallbacks: Application Support instead of the App Group (the app and widget then don't share a store), in-memory, local-only, and `.standard` UserDefaults (`Persistence.swift:36, 48-49, 110-120`).
  - Other conditions for `canSync`: an empty container ID or a missing App Group container (`Persistence.swift:17-19`).
  - The DEBUG `"demoData"` key on the iPhone and on the watch.
  - Watch format edge cases: unknown trackers, cleared options, and fields missing from `values`.
  - `build.sh` internals: it uses `/usr/bin/python3 -I`, the last `MODE` flag wins, and it prints error lines and an App ID limit hint on failure.
