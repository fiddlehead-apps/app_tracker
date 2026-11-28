# Visible Entry to Hidden Trackers

*   **Author:** Christoph Schneider
*   **Status:** Implemented (stages 1–4)
*   **Date:** 2026-11-27

--------------------------------------------------------------------------------

## Overview

Sola Tracker lets you hide trackers that are more private than others, such as medication or symptoms. Hidden trackers don't appear in the tracker list, widgets, the Apple Watch app, Shortcuts suggestions or the CSV export. Today the only way back to them is a secret gesture. This design replaces that gesture with a small, always-visible "Hidden" row at the bottom of the tracker list. The row is protected by Face ID, Touch ID or the device passcode on every use, the way the iOS App Library shows a Hidden folder that is always there and always locked.

The change is mostly in the iPhone app's views (`SolaTracker/Views/`) and the hidden-tracker helpers (`SolaTracker/Hidden.swift`). It also touches tracker creation (`SolaTracker/Drafts.swift`) and CSV import and export (`SolaTracker/CSV.swift`), and it updates the App Store texts and the READMEs. The data model does not change: a tracker is hidden when `Tracker.isHidden` is true, as today.

## The Problem

To see hidden trackers today, you tap five times, with at most 1200 ms between taps, on the date above the tracker list or on the Version row in Settings. Then you confirm with Face ID, Touch ID or the passcode (`SolaTracker/Hidden.swift:MultiTap`, `SolaTracker/Views/HomeView.swift:TrackerListView.dateLine`, `SolaTracker/Views/SettingsView.swift`). This causes three problems:

1. **People don't find it.** Nothing on screen hints at the gesture. Someone who hides a tracker and forgets the gesture has no visible way back, and the App Store description doesn't explain it either.
2. **It feels secretive.** An undocumented tap sequence that opens a hidden area reads as a hidden compartment, not as a privacy setting. The goal is a normal privacy feature, comparable to Hidden albums in Photos.
3. **It risks App Review.** App Review has guidelines against hidden or undocumented features. Today the review notes have to describe the tap sequence (`appstore/metadata.md:133, 137`) so the reviewer can find it.

Two weaknesses in today's design become more visible once the feature is easy to find:

*   **On a device without a passcode, a tracker can be hidden but never shown again.** The long-press "Hide" works without any check. Opening hidden trackers fails silently when no passcode is set, because `Unlock.run()` returns the same `false` for "no passcode", "cancelled" and "failed". A tracker hidden on such a device can't be shown, unhidden, exported or deleted.
*   **A hidden tracker's name can stay on the tracker list.** After +1 on a hidden tracker, the toast "Logged <name>" lives on the root view. Swiping back to the tracker list leaves it visible for a few seconds, with Undo and Details buttons.

**Proposed solution in one sentence:** replace both gestures with an eye-slash "Hidden" row that is always shown at the bottom of the tracker list. Tapping it asks for Face ID / Touch ID / passcode every time and opens the existing hidden-trackers screen, which supports the same actions as the tracker list.

## Goals

*   **One visible way in.** An eye-slash "Hidden" row is always shown at the bottom of the tracker list, including when the list is empty. It never appears on the hidden screen itself. Its look, position and text never change with the data: no count, no badge, no difference between zero and many hidden trackers.
*   **Authentication on every open.** Each tap on the row asks for Face ID, Touch ID or the device passcode, with the same prompt whether or not anything is hidden. Only one prompt runs at a time. A success that arrives after the app went to the background is ignored.
*   **Hiding needs authentication too.** "Hide" on a tracker in the tracker list asks for Face ID / Touch ID / passcode every time, and the tracker is hidden only after that succeeds. This replaces today's "Hide this tracker?" confirmation.
*   **A clear message without a passcode.** When the device has no passcode, tapping the row or choosing Hide shows a message that hidden trackers need a device passcode and that setting one shows any existing hidden trackers again. Cancelling or failing authentication shows nothing.
*   **Same actions on the hidden screen.** The hidden screen supports +1, details, editing, logging with details, Unhide, and a "+" that creates a new tracker. A tracker created there is hidden when it is first saved and is never visible, not even briefly, in the list, widgets, the watch or iCloud.
*   **You stay in the hidden area.** Detail, edit, delete, Unhide and new entries keep you in the hidden area until you leave it or the app goes to the background:
    *   Deleting a hidden tracker returns to the hidden list.
    *   Unhide in a hidden tracker's detail view returns to the hidden list and shows "Moved to your tracker list".
    *   A hidden tracker's name never remains on the tracker list in a toast.
*   **Locking stays as it is.** Going to the background returns to the tracker list, and the app-switcher cover hides the screen while hidden content is shown.
*   **Hidden data doesn't leak through import.** CSV import matches tracker names only against visible trackers. It never writes into a hidden tracker, and its summary (imported, duplicates, new trackers) never reflects hidden data.
*   **The gesture is gone, and the texts are accurate.** Both 5-tap gestures and their code are removed. The following say Hidden opens with Face ID, Touch ID or the device passcode, and describe the row instead of the gesture:
    *   the App Store description;
    *   the App Review notes;
    *   the in-app footers;
    *   the READMEs;
    *   the German strings.

**Separate deliverable** (independent of the goals above, can ship later):

*   **Export of hidden trackers.** The hidden screen gets its own CSV export that contains only the hidden trackers, in the same format as the Settings export. It warns that the file is not protected. The Settings export keeps leaving hidden trackers out.

**Optional** (not required by any goal):

*   **A code cleanup.** A shared tracker list that takes a scope (tracker list or hidden), with shared filters next to `Tracker.visible`, would replace the growing number of `hidden: Bool` branches and hand-written `isHidden` filters. The design must work without it.

## Non-Goals

*   **Protection from someone who knows the device passcode.** Knowing the passcode opens Hidden, as does an alternate Face ID appearance enrolled on the device. This is accepted.
*   **Faster logging for hidden trackers.** Each open needs authentication, and hidden trackers have no widget, watch or Shortcuts-suggestion shortcut. This is accepted.
*   **Encryption or separate storage.** Hidden is a display filter. Hidden trackers stay in the same SwiftData store, iCloud sync and device backups as all others.
*   **Hiding that the feature exists.** The row is always visible by design.
*   **Hiding tracker names outside the app.** Shortcuts set up before a tracker was hidden, and the widget's configuration sheet, may still show its name. They must not show its entries or values.
*   **Reordering hidden trackers.** Deferred; hidden trackers keep the order they were created in.
*   **Importing into hidden trackers.** Import always creates visible trackers; you hide them afterwards.
*   **A bypass on devices without a passcode.** Trackers hidden before the passcode was removed stay unreachable until a passcode is set again. They are not deleted.
*   **Per-tracker locks, an app PIN or an app-wide lock.**
*   **A setting that hides the row.**
*   **Immediate removal from other devices.** Widgets on other synced devices, and a watch that is offline, update when they next refresh.
*   **A 3D flip animation.** "Flip to the back" is how to think about the feature. The hidden screen opens with a normal navigation push.

## Decisions (2026-11-28)

The former open questions, all settled by the author:

*   **The row.**
    *   Label "Hidden" (German "Ausgeblendet"), as in Photos and the App Library. The hidden screen's title stays "Hidden trackers" (German "Ausgeblendete Tracker").
    *   It is the last item of the scrolling list, after the trackers, and is not pinned.
    *   It looks like a plain Settings cell: grey eye-slash icon, "Hidden" in secondary text, a chevron, low height. It must never look like a tracker card.
    *   VoiceOver label "Hidden trackers", hint "Asks for Face ID, Touch ID or your passcode." Both texts are fixed.
    *   The empty tracker list keeps "Nothing to track yet" unchanged, with the row added at the bottom. Its text never depends on whether trackers are hidden.
    *   The date line stays but is no longer tappable.
*   **The no-passcode message.** An alert titled "Hidden trackers need a passcode", with the message "Set a passcode in Settings > Face ID & Passcode. Trackers you hid earlier show up again once a passcode is set." and an OK button only. Opening Hidden and choosing Hide show the same alert.
*   **German wording.** Use the iOS terms throughout: Ausblenden / Einblenden / Ausgeblendet, replacing "Verstecken" and "Wieder einblenden".
*   **Creating a hidden tracker.**
    *   A "+" in the hidden screen's toolbar opens the same template gallery and editor as on the tracker list.
    *   The hidden empty state gets a "Create a hidden tracker" button and the text "Touch and hold a tracker in your list and choose Hide, or create one here."
    *   The gallery and editor are titled "New hidden tracker". The editor shows: "This tracker will be hidden. It won't show up in your list, widgets, Shortcuts suggestions or on Apple Watch."
*   **Where an unhidden tracker lands.** At the end of the tracker list.
*   **Unsaved input on going to the background.** Losing it is accepted, as today.
*   **iCloud.** Settings gets one line saying hidden status syncs over iCloud and each device unlocks with its own passcode.
*   **Verification.** A manual checklist run on the simulator, no new test target.


## Verification Checklist

Run on a device or simulator, in English and German, with `-demoData YES` for sample data. The simulator has no passcode until Face ID is enrolled (Features > Face ID > Enrolled), so it covers both the passcode and the no-passcode cases.

**The row**

1. The tracker list ends with a grey "Hidden" row (eye-slash, chevron). It looks the same with zero and with several hidden trackers. It does not appear on the hidden screen.
2. Delete or hide every tracker: the empty list still shows "Nothing to track yet", with the Hidden row at the bottom.
3. The date above the trackers and the Version row in Settings do nothing when tapped five times.
4. VoiceOver reads the row as "Hidden trackers, button" with the hint "Asks for Face ID, Touch ID or your passcode."

**Unlocking**

5. With Face ID enrolled: tapping the row asks for Face ID every time, also when nothing is hidden. Success opens "Hidden trackers"; cancel or a failed match shows nothing.
6. Tapping the row twice quickly shows only one prompt.
7. Without a passcode (Face ID not enrolled): tapping the row shows "Hidden trackers need a passcode". Choosing Hide on a tracker shows the same alert, and the tracker stays visible.
8. Going to the background while on the hidden screen, a hidden tracker's detail, or a sheet opened from them returns to the tracker list. The app switcher shows a blank screen.

**Hiding and unhiding**

9. Hide asks for Face ID every time. After success the tracker leaves the list, the widgets and the watch. Cancel leaves it visible.
10. Unhide in the hidden list's menu, or in a hidden tracker's detail view, shows "Moved to your tracker list", stays on the hidden list, and puts the tracker at the end of the tracker list.
11. +1 on a hidden quick-log tracker, then swipe back to the tracker list: the "Logged …" toast disappears immediately.

**The hidden screen**

12. "+" and, on an empty hidden screen, "Create a hidden tracker" open "New hidden tracker". The editor shows the note that the tracker will be hidden.
13. Save a new hidden tracker: it appears only on the hidden screen. It never shows in the tracker list, in the widgets' tracker picker or on the watch, not even briefly.
14. Editing a hidden tracker keeps it hidden; editing a visible one keeps it visible.
15. Deleting a hidden tracker from its editor lands on the hidden list, not on the tracker list. Deleting a visible tracker lands on the tracker list as before.
16. Logging with details, editing entries and the detail view work on hidden trackers as on visible ones.

**Data**

17. Settings > Export CSV contains no rows of hidden trackers.
18. Import a CSV whose tracker name matches only a hidden tracker: a new visible tracker with that name is created, the hidden tracker gets no entries, and the summary shows "New trackers: 1".
19. With iCloud sync on, the Settings footer says hidden trackers are hidden on all devices and each device opens them with its own passcode.

**Texts**

20. No screen says "home screen" or (in German) "versteckt"; Hide / Unhide read "Ausblenden" / "Einblenden" in German.

--------------------------------------------------------------------------------

*Drafted with EGM*
