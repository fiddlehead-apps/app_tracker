# Visible entry to hidden trackers

* **Author:** Christoph Schneider
* **Date:** 2026-11-26

## Overview

Sola Tracker can hide trackers that are more private than others, such as medication. Today the only way to see them is a secret gesture. You tap five times, at most 1200 ms apart, on the date above the trackers or on the Version row in Settings, then confirm with Face ID, Touch ID or the device passcode. Users won't find the gesture, it feels secretive, and App Review may object to a hidden feature. The App Review notes (`appstore/metadata.md:133, 137`) currently have to explain it.

This change replaces both gestures with a row at the bottom of the tracker list. The row has an eye-slash icon and is always there, the way the Hidden folder is always there in the iOS App Library. Tapping it asks for Face ID / Touch ID / passcode every time and opens the hidden-trackers screen. That screen supports the same actions as the main list, including creating a tracker that is hidden from the start. When nothing is hidden, it explains how to hide a tracker. On a device without a passcode, tapping the row shows an explanation instead. Going to the background returns to the main list. Hidden trackers stay out of widgets, the Apple Watch, Shortcuts suggestions and CSV export.

The goal is a normal, visible privacy feature. It is not a secret compartment.

## Analysis

### The change is smaller than it sounds

Most of the feature already exists:

- **Navigation:** the push to the hidden screen (`Route.hidden`); the hidden list with +1, details, Edit, Log and Unhide (`TrackerListView(hidden: true)`); the "No hidden trackers" empty state; landing back on the hidden list after a hidden tracker's detail.
- **Locking:** the lock on going to the background (`lockHidden`) and the app-switcher cover (`privacyCover`).
- **Exclusion:** keeping hidden trackers out of widgets, the watch, Shortcuts suggestions and CSV export, all through `Tracker.visible`.
- **Authentication:** `unlockHidden` already asks for Face ID every time and never checks whether anything is hidden.

The code has no flip animation, so a plain push needs no animation work.

The new work:

- remove the gestures;
- add the row;
- give the unlock a result that can tell "no passcode" apart;
- create trackers as hidden from the start;
- reorder hidden trackers;
- fix the gaps below;
- update texts and docs.

### Risks found, most severe first

1. **A new hidden tracker would briefly be visible.** `TrackerDraft.apply` saves the new tracker as visible, reloads the widgets and triggers a watch push and iCloud upload (`SolaTracker/Drafts.swift:59-93`, `WatchBridge.swift:26`). Calling `setHidden(true)` afterwards is too late.
   - The draft needs a hidden flag that is set before the first save. Only new trackers may set it; edits never change it.
   - The hidden screen also has no "+" today. Only the main list's toolbar has one (`HomeView.swift:50-61`).
2. **"No passcode" can't be detected, and Hide still works without a passcode.** `Unlock.run()` returns `false` for no passcode, for a cancel and for a failure alike (`Hidden.swift:8-13`). Shown on that `false`, the planned explanation would also appear after every cancel.
   - Worse, the long-press Hide works on a device without a passcode. The tracker then becomes unreachable: it can't be unhidden, exported or deleted. The same happens when a user removes their passcode later.
   - The unlock needs three results (unlocked / cancelled or failed / unavailable).
   - Hide needs the same check, and one shared message that names the iOS setting (Settings > Face ID & Passcode).
3. **The device passcode also opens hidden trackers.** The unlock falls back to the passcode (`.deviceOwnerAuthentication`). Someone who knows your passcode, or has an alternate Face ID appearance enrolled, can open Hidden. The App Store text says "only with Face ID or Touch ID" (`appstore/metadata.md:72, 120`), which is not accurate.
   - The options are to say this honestly or to require biometrics only. Biometrics only brings lockout and recovery problems.
4. **The main list has no reorder.** Reorder lives in Settings, which opens without Face ID and shows only visible trackers (`SettingsView.swift:156-181`).
   - Reordering renumbers only visible trackers, so hidden and visible trackers already share order numbers. After an unhide, where the tracker lands is undefined. That also affects the widget's "first four".
   - A hidden reorder needs its own screen behind the lock and a numbering rule.
5. **Deleting a hidden tracker goes to the main list.** `HomeView.delete` clears the whole path (`HomeView.swift:141-150`), so you have to authenticate again.
   - Unhide from the detail view leaves you on a screen that is no longer treated as hidden.
6. **A hidden tracker's name can stay on the main list.** After +1 on the hidden screen, the toast "Logged <name>" with Undo sits on the root view (`HomeView.swift:294, 98-112`). Swiping back to the main list leaves it showing for several seconds. This is an existing bug, and a visible entry point makes it more likely.
7. **Other places still reveal hidden trackers.**
   - A shortcut or small widget set up before hiding still shows the tracker's real name in the Shortcuts app or the widget's edit sheet, and can still log to it without authentication (`Shared/Intents.swift:31-50`).
   - CSV import matches names against hidden trackers too. A crafted file reports "New trackers: 0", which confirms the tracker exists, and writes into it silently (`CSV.swift:111, 127`).
   - A small widget configured for a tracker that is later hidden switches to "pick a tracker", which hints that the tracker was hidden.
8. **The lock behaviour isn't written down.** Nothing stops two quick taps from showing two prompts. A Face ID success that arrives after the app went to the background still opens the hidden list (`HomeView.swift:125-130`). Which LocalAuthentication errors stay silent is not decided.
   - The rule "a screen shows hidden data only if it is a hidden route, or a sheet opened from one" exists only implicitly.
9. **Daily logging gets slower.** Medication is logged daily. Each log means: open the app, tap the row, authenticate, tap +1. The fast paths (widget, watch, Shortcuts suggestions) are switched off for exactly these trackers.
10. **Hidden data can't be backed up.** CSV export leaves it out because Settings has no lock (`CSV.swift:15`). Import always creates visible trackers, so restoring on a new device would expose them.
11. **Going to the background discards unsaved input.** A half-filled entry form or a new hidden tracker is lost when you switch apps, for example to look up a dose. This happens today too, but a visible everyday feature makes it more common.
12. **Placement and wording.** When the main list is empty it is replaced by a `ContentUnavailableView` (`HomeView.swift:189-201`), so "bottom of the list" needs a second place in that layout, or one pinned position.
    - The row must look different from a tracker card, because a tracker could be named "Hidden".
    - It must never show a count or badge, and it must not appear on the hidden screen itself.
    - "Startbildschirm" / "home screen" is Apple's term for the iOS Home Screen, not the app's list.
    - German "Verstecken" / "Wieder einblenden" don't pair; check what iOS uses ("Ausgeblendet").
13. **Code structure.** `hidden: Bool` already drives five branches in `TrackerListView`, and this change would add about four more. The hidden filter is written by hand in several places (`CSV.swift:38`, `SettingsView.swift:9, 158`, `HomeView.swift:175`).
    - The reviewers suggest one shared list that takes a scope (main / hidden), two thin screens around it, and shared filter descriptors next to `Tracker.visible`.
14. **Texts and docs describe the gesture.** These all need updates:
    - the App Review notes;
    - the README feature list and the folder READMEs;
    - `scripts/de.json`;
    - the App Store screenshots, since the main list gains a row;
    - the in-app promises (`HomeView.swift:231, 253`, `SettingsView.swift:48`), which currently disagree with each other about what hidden trackers are excluded from.
15. **No tests.** The project has no test target, and `./build.sh --sim` only checks that the code compiles. The reviewers drafted a list of about 20 acceptance checks.
    - On a simulator without enrolled Face ID, the no-passcode path can be exercised.

Also to clean up: `MultiTap` / `onMultiTap`, the tappable date line, and `SettingsView.onUnlock` all become dead code.

### Trade-offs that can't be avoided, and how to soften them

- **A visible entry point vs. not revealing that anything is hidden.** The row reveals nothing as long as it never depends on the data: always shown, always asks for Face ID with the same text, no count. Someone watching you tap it and pass Face ID still learns you use the feature. That can't be removed.
- **Privacy vs. fast logging.** Two options:
  - A write-only path, such as an "Add to Shortcuts" action on a hidden tracker, named by the user. It would show up in the Shortcuts app.
  - Face ID once per app session instead of on every open. That reverses a decision already made.
- **Privacy vs. owning your data.** "Export hidden trackers" could live on the locked hidden screen, and an import started there could create hidden trackers. The exported file is plain text and would need a warning.
- **Working for everyone vs. hiding from people who know the passcode.** Device authentication can't do both. The honest fix is to say so.

**Ideal result:** for you, hidden trackers work like the others at the cost of one authentication per open. To anyone else, the app looks the same whether zero or twenty trackers are hidden. It is built almost entirely from parts that already exist, with no new stored state and no new secret.

## Goals vs. Non-Goals

* **In-Scope Goals:**
  * One always-present "Hidden" row (eye-slash) at the bottom of the tracker list, also when the list is empty, never on the hidden screen. No count, badge or other change based on data.
  * Face ID / Touch ID / passcode on every open, with the same prompt whether or not anything is hidden. Only one prompt at a time. A success that arrives after the app went to the background is ignored.
  * The unlock reports three results. Without a passcode, a message explains that hidden trackers need one; it is shown when opening and when hiding. Cancel and failure stay silent.
  * Hiding a tracker from the main list asks for Face ID / Touch ID / passcode every time, and the tracker is hidden only after that succeeds. This replaces the "Hide this tracker?" dialog. Creating a hidden tracker on the hidden screen needs no extra prompt, because that screen is already unlocked.
  * The hidden screen offers the same actions as the main list, including "+". A tracker created there is never saved as visible, not even for a moment.
  * Detail, edit, delete and new entries stay in the hidden area until you leave it or the app goes to the background. Deleting a hidden tracker returns to the hidden list, not to the main list. A hidden tracker's name never remains on the main list in a toast.
  * The hidden screen has its own "Export" that writes a CSV of the hidden trackers only, in the same format as the main export. The Settings export keeps leaving them out. The file is plain text outside the app's protection, and the export says so.
  * CSV import always creates and fills visible trackers. To hide imported trackers, you hide them one by one afterwards.
  * CSV import matches tracker names only against visible trackers. A row whose name matches a hidden tracker creates a new visible tracker with that name. Import never writes into a hidden tracker, and its counts (imported, duplicates, new trackers) never reflect hidden data. Re-importing your own hidden export on the same device therefore creates visible duplicates.
  * Unhide in a hidden tracker's detail view returns to the hidden list and shows a toast such as "Moved to your tracker list".
  * The lock on going to the background and the app-switcher cover stay as they are.
  * Hidden trackers stay out of widgets, the watch, Shortcuts suggestions and CSV export, through one shared filter.
  * Both 5-tap gestures and their code are removed. The App Review notes, the App Store text, the READMEs and the German strings describe the row. They also say accurately what unlocks it: Face ID, Touch ID or the device passcode. Today `appstore/metadata.md:72, 120` says "only with Face ID or Touch ID".
* **Out-of-Scope Non-Goals:**
  * Protection against someone who knows the device passcode or has an alternate Face ID appearance enrolled.
  * Encryption, a separate store, or keeping hidden data out of iCloud or backups. Hidden is a display filter.
  * Hiding that the feature exists.
  * Per-tracker locks, an app PIN, or an app-wide lock.
  * A setting to hide the row itself.
  * Hidden trackers on the watch or in widgets.
  * Removing hidden trackers immediately from widgets on other synced devices or from an offline watch.
  * A 3D flip animation.
  * Reordering hidden trackers. Deferred to a later version; hidden trackers keep their creation order.
  * Hiding tracker names outside the app. Shortcuts set up before hiding, widget configuration and CSV import may show a hidden tracker's name. They must not show its entries or values.
  * Importing straight into hidden trackers.

## Alternatives Weighed

* **Keep the 5-tap gesture.** Rejected by the author: users won't find it, it feels secretive, and it risks App Review.
* **A real 3D flip of the main list.** Rejected by the author, who asked for a simple solution. A navigation push already exists, keeps swipe-back working and needs no Reduce Motion or VoiceOver special cases.
* **Show the row only when something is hidden, or show a count.** Rejected by the author, who wants it always visible like the iOS Hidden folder. Every reviewer agreed, because either version reveals whether hidden trackers exist.
* **Skip Face ID when nothing is hidden.** Rejected by the author: Face ID on every open. Skipping it would reveal that nothing is hidden.
* **Open without authentication when the device has no passcode.** Rejected by the author: the feature doesn't work without a passcode, and the row explains why.
* **Face ID once per app session instead of on every open.** Rejected by the author: Face ID on every open. The reviewers raised it again as a way to make daily logging faster.
* **A faster logging path for hidden trackers (a write-only shortcut, or Face ID once per session).** Rejected by the author: the extra steps for logging a hidden tracker are accepted as the price of hiding it.
* **Biometrics only (`.deviceOwnerAuthenticationWithBiometrics`).** Rejected by the author: someone who knows the device passcode may open hidden trackers. Biometrics only would also bring lockout and recovery problems.
* **Authenticate only before the first Hide.** Considered by the author, then extended to every Hide. A one-time check goes stale once the passcode is removed later, and every later Hide would strand data again.
* **Show hidden trackers without authentication on a device that has no passcode.** Removing a passcode requires entering it, so under the accepted threat model this would not weaken protection against people who don't know the passcode. Still rejected by the author's rule "no bypass": a phone without a passcode is open to anyone who picks it up.

These alternatives were raised in the review and are not decided yet:

* **A "Hidden trackers" row in Settings.** The smallest code change, since Settings already has the wiring. It is less discoverable than the list row.
* **An eye button in the toolbar.** No change to the empty state and no scrolling, but a third toolbar item.
* **Lock trackers in place instead of hiding them.** The tracker stays in the list, blurred until authentication. This is the most discoverable option, but it shows that locked trackers exist and how many.

## Key Decisions & Staging for Next Steps

**Decided by the author:**

* Face ID / Touch ID / passcode on every open.
* Without a passcode, the row stays and explains itself; there is no bypass.
* The hidden screen gets the same actions as the main list, including creating a tracker that is hidden from the start.
* Leaving a hidden tracker's detail lands on the hidden list.
* An eye-slash row at the bottom of the list.
* A normal push instead of a flip animation.
* All 5-tap gestures are removed.
* Going to the background returns to the main list.
* **The passcode fallback stays.** Knowing the device passcode opens hidden trackers. The App Store text is corrected to say so.
* **Hide requires authentication every time.** The tracker is hidden only after Face ID / Touch ID / passcode succeeds. Without a passcode it can't be hidden, and the passcode message appears instead. This prevents a tracker from being hidden on a device without a passcode.
* **Trackers hidden before the passcode was removed stay unreachable** until a passcode is set again. They are not deleted. The row's message says to set a passcode to see them.
* **Logging friction is accepted.** Hidden trackers have no widget, watch or Shortcuts-suggestion fast path, and each open needs authentication.
* **Hidden reorder is deferred** to a later version.
* **Deleting a hidden tracker returns to the hidden list.**
* **Names may leak outside the app; data may not.** Shortcuts, widget configuration and CSV import may show a hidden tracker's name, but not its entries or values.
* **Export of hidden trackers** is available from the hidden screen only.
* **Import never creates hidden trackers.** Imported trackers are visible, and you hide them afterwards.
* **Import ignores hidden trackers when matching names.** A name match with a hidden tracker creates a new visible tracker, so the duplicate count can't reveal hidden entries.
* **Unhide in the detail view** returns to the hidden list, with a toast.

**Open, to settle before or during `/egm-draft`:**

1. *(settled: the passcode fallback stays; see above)*
2. *(settled: Hide requires authentication; see above)*
3. *(settled: hidden reorder is deferred)* Still open: where does an unhidden tracker land in the main list? Today hidden and visible trackers can share order numbers, so the position is undefined.
4. *(settled: delete and Unhide both return to the hidden list)*
5. **Creating a hidden tracker:** "+" only, or also a button in the hidden empty state? Should the editor say "This tracker will be hidden"?
6. *(settled: names may show, data may not; import matches only visible trackers)*
7. *(settled: export from the hidden screen; import is always visible)*
8. *(settled: no faster logging path; the friction is accepted)*
9. **The row:** its label ("Hidden" / "Hidden trackers"; German "Versteckt" / "Ausgeblendet"), whether it is a scrolling last item or pinned, its style and its VoiceOver text. What does the empty main list say when every tracker is hidden?
10. **Background:** is losing unsaved input on going to the background accepted?
11. **iCloud:** hidden status syncs, and each device unlocks with its own passcode. Should the app say so?
12. **Verification:** add a test target, or write a manual test script?

**Possible stages, each one usable on its own:**

1. A refactor with no visible change: shared filters, a scoped list, the three-result unlock, the order rule.
2. The row, the no-passcode message, removing the gestures, the toast fix.
3. Hidden-screen actions: create hidden through the draft flag, hidden reorder, delete returning to the hidden list.
4. READMEs, `scripts/de.json`, App Store text and review notes, screenshots.
