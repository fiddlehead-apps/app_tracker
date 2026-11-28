# Views

## Overview

The SwiftUI screens and reusable components of the Sola Tracker iPhone app. `HomeView` is
the navigation root: it owns the navigation path, the one sheet that can be open
(`ActiveSheet`), the undo toast, and locking/unlocking of hidden trackers. The other screens
are the tracker detail (stats, calendar heatmap, timeline charts, entry list), the entry form,
the tracker and field editors, the template gallery and Settings (reorder, CSV import/export,
iCloud sync toggle).

These files belong to the `SolaTracker` app target only (the `SolaTracker` folder is a
synchronized root group in `SolaTracker.xcodeproj/project.pbxproj`). They depend on the
SwiftData models and helpers in `Shared/` (`Tracker`, `Entry`, `EntryValue`, `TrackerField`,
`EntryFactory`, `Persistence`, `Day`, `Fmt`, `MultiValue`) and on `Palette` / `PillPalette`
in `WatchSync/Palette.swift`, and on the parent folder's `TrackerDraft`, `FieldDraft`,
`Templates`, `SymbolChoices`, `CSV`, `Unlock`, `HiddenTrackersRow`, `passcodeNeededAlert` and `privacyCover`
(see [../README.md](../README.md)).

## Interface

Navigation and tracker list:

- `HomeView.swift:ActiveSheet`: every sheet `HomeView` presents: `.newTracker(hidden: Bool)`, `.editTracker(Tracker)`, `.newEntry(Tracker, day: Date?)`, `.editEntry(Entry)`, `.settings`. Child screens open sheets by setting a `Binding<ActiveSheet?>`.
- `HomeView.swift:Route`: navigation destinations `.tracker(Tracker)` and `.hidden`; `showsHidden` is true for `.hidden` and for a hidden tracker.
- `HomeView.swift:HomeView(refreshID:)`: the root screen. `refreshID` is applied as `.id(...)` to the list and detail screens so they re-run their queries.
- `HomeView.swift:TrackerListView(hidden:sheet:toast:path:onUnlock:onHide:)`: the tracker cards, either the tracker list (`hidden: false`) or the hidden trackers (`hidden: true`), with a context menu for Unhide, Log with details, Log instantly, Edit tracker and Hide. `onUnlock` and `onHide` are set only on the tracker list; `onUnlock` adds the `HiddenTrackersRow` after the cards, or at the bottom of the empty state.

Tracker detail:

- `TrackerDetailView.swift:TrackerDetailView(tracker:sheet:onUnhide:)`: stats, heatmap, timeline and the entries list for one tracker.
- `TrackerDetailView.swift:EntryRow(entry:fields:)`: one entry with its time, field values (textual values as pills) and note.
- `TrackerDetailView.swift:StatsRow(counts:color:goal:)`: Today / This week / This month / All time counts, plus goal hits in the last 30 days and the streak when `goal > 0`.
- `TrackerDetailView.swift:CalendarHeatmap(counts:color:selected:)`: 15 weeks of day cells, paging back to earlier weeks; tapping a day sets `selected`.
- `TimelineSection.swift:TimelineSection(tracker:entries:)`: 14/30/90-day line charts, one for the entry count and one per field.
- `TimelineSection.swift:ChartModel`, `ChartModel.Kind` (`count`, `number`, `duration`, `rating`), `ChartPoint`, `ChartCard(model:selected:)`: chart data and rendering.
- `TimelineSection.swift:ChartScrubber(onTap:onScrub:)`: a `UIViewRepresentable` with UIKit tap and pan recognizers for selecting a day on a chart inside a vertical `ScrollView`.

Logging and editing:

- `EntryFormView.swift:EntryFormView(tracker:entry:day:)`: create (`entry == nil`) or edit an entry: date, optional time, one input per field, note, delete.
- `EntryFormView.swift:FieldInput`: per-field form state (`text`, `number`, `numberText`, `pendingOption`, `isEmpty`, `isInvalidNumber`).
- `EntryFormView.swift:FieldInputView(field:input:color:)`: the input control for each `FieldKind` (text with suggestions, choice, multiple choice with "Add option", number with stepper, duration, rating, yes/no).
- `EntryFormView.swift:DurationPicker(minutes:)`, `EntryFormView.swift:RatingPicker(value:color:)`: duration wheels with 5/10/15/30/60 min presets; 1 to 5 stars (tapping the selected star clears the value).
- `TrackerEditorView.swift:TrackerEditorView(tracker:draft:onDone:)`: create (`tracker == nil`) or edit a tracker through a `TrackerDraft`. `onDone(Bool)` is called after save, cancel or delete; `true` means the user confirmed deletion.
- `TrackerEditorView.swift:FieldEditorView(field:color:)`: edits one `FieldDraft`: name, type, options, unit, default value, timeline aggregate.
- `NewTrackerView.swift:NewTrackerView(hidden:)`: the template gallery with search. Picking a template or "Blank tracker" pushes `TrackerEditorView` with a prefilled draft. With `hidden: true` (from the hidden screen's "+" or its "Create a hidden tracker" button) the draft has `isHidden = true`, both screens are titled "New hidden tracker", and the editor shows a note that the tracker will be hidden.
- `SettingsView.swift:SettingsView()`: Reorder trackers, Export/Import CSV, iCloud sync toggle, Version row.
- `SettingsView.swift:ReorderView`: drag to reorder the visible trackers.

Reusable components:

- `Components.swift:Toast` (`message`, `entry`, `isHidden`), `Components.swift:ToastView(toast:onDismiss:onDetails:)`: bottom capsule with a message; dismisses itself after 5 seconds. When `toast.entry` is set it adds Undo, and Details as well if the entry's tracker has fields.
- `Components.swift:TrackerCard(tracker:counts:onPlus:)`: home card with today's count, goal, tally marks, the +1 button and a 7-day `WeekStrip`.
- `Components.swift:PlusCircle`, `Components.swift:PressableStyle`, `Components.swift:WeekStrip`, `Components.swift:TallyMarks`: the +1 button with goal-progress ring, press-scale button style, 7-day count strip, and tally marks drawn in groups of five (up to 20, then "+N").
- `Components.swift:Pill(text:isOn:small:)`: a value shown as a capsule colored by `PillPalette.color(for:)`.
- `Components.swift:FlowChips(items:selected:wrap:onTap:)`: tappable pills, wrapped with `FlowLayout` or scrolling sideways; selection is compared case-insensitively.
- `Components.swift:FlowLayout(spacing:lineSpacing:)`: a `Layout` that places subviews left to right and wraps lines.
- `LineArt.swift:LineArt(area:width:lineWidth:color:draw:)`, `LineArt.swift:Path.addFiddlehead(at:heading:radius:turns:left:)`, `LineArt.swift:TallyIllustration`: line drawings in the app icon's coordinate space (1024 px canvas, see `tools/make_icon.py`); `TallyIllustration` is the empty-state image on the home screen.

Subdirectories: none.

## Invariants

- At most one app sheet is open at a time: all app sheets go through `HomeView.swift:HomeView.sheet` (`ActiveSheet?`), and `ActiveSheet.id` gives each case its own identity. The only exception is the system file pickers that Settings presents on top of its own sheet (`.fileExporter`, `.fileImporter` in `SettingsView.swift`).
- Hidden trackers open only after authentication: `HomeView.swift:HomeView.unlockHidden` clears `sheet` and `toast` and sets `path = [.hidden]` only when `Unlock.run()` returns `.unlocked`. Only one prompt runs at a time (`unlocking`), and a success that arrives after the app went to the background is ignored (`lockGeneration`, incremented on `.background`). The only way in is the `HiddenTrackersRow`. When `Unlock.run()` returns `.unavailable` (no device passcode), `passcodeNeeded` shows `passcodeNeededAlert`; a cancel or failure shows nothing.
- Going to the background re-locks: `HomeView.swift:HomeView.body` `onChange(of: scenePhase)` calls `lockHidden()` on `.background`. If the path contains a `showsHidden` route, it removes every route from that one onward and clears `sheet` and `toast`; otherwise it changes nothing.
- Hiding a tracker asks for Face ID / Touch ID / passcode every time (`HomeView.swift:HomeView.hide`, reason "Hide this tracker"). The tracker is hidden only on `.unlocked`; `.unavailable` shows the same passcode alert as the row. It shares the `unlocking` guard with `unlockHidden`.
- A toast about a hidden tracker (`Toast.isHidden`, set in `TrackerListView.plusTapped`) is cleared as soon as `showsHidden` turns false, so a hidden tracker's name never stays on the tracker list (`HomeView.swift:HomeView.body` `onChange(of: showsHidden)`).
- While any hidden content is on screen and the scene is not `.active`, the navigation stack and every sheet are covered with `privacyCover(cover)` (`HomeView.swift:HomeView.body`).
- Deleting a tracker first removes its screens from the path (`popScreens(of:)`, keeping the routes before them, so a hidden tracker's delete lands on the hidden list) and clears the toast, then deletes after 600 ms, so no screen still shows it (`HomeView.swift:HomeView.delete`).
- Unhide in a hidden tracker's detail view (`HomeView.swift:HomeView.unhide`, passed as `onUnhide`) pops back to the hidden list, unhides, and shows the toast "Moved to your tracker list". Unhide in the hidden list's context menu shows the same toast. `TrackerEditorView` never deletes the tracker itself; it calls `onDone(true)` and the presenter deletes it (`TrackerEditorView.swift:TrackerEditorView.body` confirmation dialog).
- A replaced toast's timer must not close its successor: `onDismiss` clears `toast` only if `self.toast?.id == toast.id` (`HomeView.swift:HomeView.body`).
- `TrackerListView` queries `Tracker.list(hidden:)` (sorted by `order`), and entries with `date >= Day.add(-6, to: Date())` (`HomeView.swift:TrackerListView.init`). `SettingsView` and `ReorderView` query `Tracker.visible` (`SettingsView.swift:SettingsView.trackers`, `SettingsView.swift:ReorderView.trackers`).
- The +1 button follows the tracker's `logMode`: `.form` opens `EntryFormView`, `.quick` logs at once via `EntryFactory.quickLog` and shows an undo toast (`HomeView.swift:TrackerListView.plusTapped`).
- `TrackerEditorView` works on a draft; nothing is written until Save (`draft.apply(to:in:)`), and Save is disabled while `!draft.isValid` (`TrackerEditorView.swift:TrackerEditorView.body`).
- A field that has saved values is removed only after confirmation; fields without saved values go immediately. Either way the values are deleted only when the tracker is saved (`TrackerEditorView.swift:TrackerEditorView.deleteFields`, `savedValueCount`).
- Entry form save rules (`EntryFormView.swift:EntryFormView.save`):
  - Save is disabled while any number field holds text that is not a number (`hasInvalidNumber`).
  - Without "Include time" the entry date is stored as the start of the day.
  - An empty input deletes the field's existing `EntryValue`.
  - A duration of 0 counts as empty.
  - Text fields store the trimmed text with `number = nil`; numeric fields store the number with `text = ""`.
  - Multiple-choice values are stored newline-joined, and options typed while logging are appended to `TrackerField.options`.
- A new entry for a day other than today starts at 12:00 with "Include time" off; otherwise it starts now with time on. Fields with a default are prefilled (`EntryFormView.swift:EntryFormView.init`).
- Timeline charts (`TimelineSection.swift:TimelineSection.categoricalModel`, `numericModel`):
  - Categorical fields show their top five values, plus an "Other" line when there are more. If one of the top five is a real value called "Other", the remainder line is named "All others"; a real "Other" ranked lower is merged into the "Other" line.
  - Ties are broken by name, so colors stay stable.
  - Ratings, and number fields with `aggregate == .average`, are averaged per day; other numeric fields are summed.
  - Yes/no values count as 1 when `>= 0.5`.
- `ChartPoint.id` is `"\(series)|\(day.timeIntervalSinceReferenceDate)"`, stable across renders (`TimelineSection.swift:ChartPoint`).
- The chart pan only begins when horizontal velocity exceeds vertical, and the page's `UIScrollView` waits for it to fail, so vertical swipes on a chart still scroll (`TimelineSection.swift:ChartScrubber.Coordinator`).
- The unfiltered entries list shows at most `limit` entries (300, raised by 300 with "Show more"); a selected day shows all of that day's entries (`TrackerDetailView.swift:TrackerDetailView.entriesSection`).
- The streak counts today only once the goal is reached (`TrackerDetailView.swift:StatsRow.streakLength`). Future days in the heatmap are blank and cannot be tapped (`TrackerDetailView.swift:CalendarHeatmap.cell`).

## Side Effects

- SwiftData writes, each followed by `context.save()` and `WidgetCenter.shared.reloadAllTimelines()` (directly or through the `Shared/Support.swift` / parent helper they call):
  - `EntryFormView.swift:EntryFormView.save`: inserts or updates `Entry` and `EntryValue`, deletes emptied values, and may append to `TrackerField.options`. "Delete entry" calls `EntryFactory.delete`.
  - `Components.swift:ToastView`: Undo calls `EntryFactory.delete`.
  - `HomeView.swift:TrackerListView`:
    - `plusTapped` and "Log instantly" call `EntryFactory.quickLog`.
    - Hide and Unhide call `Tracker.setHidden(_:in:)`, which also pushes to the watch (`SolaTracker/Hidden.swift`).
  - `HomeView.swift:HomeView.delete`: `context.delete(tracker)`.
  - `TrackerDetailView.swift:TrackerDetailView`: Unhide calls `onUnhide` (`HomeView.unhide`, which calls `setHidden(false, in:)`); Delete in the entry context menu calls `EntryFactory.delete`.
  - `TrackerEditorView.swift:TrackerEditorView.body`: Save calls `TrackerDraft.apply(to:in:)` (`SolaTracker/Drafts.swift`).
  - `SettingsView.swift:ReorderView.body`: `onMove` rewrites `Tracker.order`.
- Saves also refresh the Apple Watch indirectly: `WatchBridge.start()` observes `ModelContext.didSave` (`SolaTracker/WatchBridge.swift`).
- `SettingsView.swift:SettingsView`:
  - Export: builds the file with `CSV.export(context:)` and writes it where the user chooses through `.fileExporter`.
  - Import (`handleImport`): reads the chosen file through a security-scoped URL, decoded as UTF-8 or else ISO Latin-1, then `CSV.importCSV(_:context:)` writes to the store.
  - iCloud sync (`setSync`): writes `Persistence.wantsSync` and `Persistence.deleteRequested` (UserDefaults in the app group, `Shared/Persistence.swift`). `turnSyncOn` first checks `Persistence.accountProblem()`, which is async.
  - Closing Settings calls `Persistence.apply()` (`onDisappear`). It reopens the store with or without iCloud, and when a deletion was requested and iCloud is off, it deletes the app's data from iCloud over the network.
- `HomeView.swift:HomeView.unlockHidden`: Face ID / Touch ID / passcode prompt via `Unlock.run()` (LocalAuthentication).
- `Components.swift:PlusCircle`: haptic feedback (`.sensoryFeedback(.increase, trigger: taps)`). `Components.swift:ToastView`: a 5-second `Task.sleep` timer that calls `onDismiss`.

## Verification

- Run: `./build.sh --sim` (compile check from the repo root; the project has no test target).
