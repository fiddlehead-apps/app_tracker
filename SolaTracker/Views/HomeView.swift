import SwiftData
import SwiftUI
import WidgetKit

enum ActiveSheet: Identifiable {
    /// `hidden`: opened from the hidden screen, creates a hidden tracker.
    case newTracker(hidden: Bool)
    case editTracker(Tracker)
    case newEntry(Tracker, day: Date?)
    case editEntry(Entry)
    case settings

    var id: String {
        switch self {
        case .newTracker(let hidden): hidden ? "new-hidden" : "new"
        case .editTracker(let t): "edit-\(t.id)"
        case .newEntry(let t, let d): "entry-\(t.id)-\(d?.timeIntervalSince1970 ?? 0)"
        case .editEntry(let e): "entry-\(e.id)"
        case .settings: "settings"
        }
    }
}

enum Route: Hashable {
    case tracker(Tracker)
    case hidden

    var showsHidden: Bool {
        switch self {
        case .tracker(let t): t.isHidden
        case .hidden: true
        }
    }
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    let refreshID: UUID
    @State private var path: [Route] = []
    @State private var sheet: ActiveSheet?
    @State private var toast: Toast?
    /// True while a Face ID / passcode prompt is up, so a second tap doesn't start another.
    @State private var unlocking = false
    /// Counts trips to the background. An unlock that finishes after one is ignored.
    @State private var lockGeneration = 0
    @State private var passcodeNeeded = false

    var body: some View {
        // Keeps hidden trackers out of the app switcher.
        let cover = scenePhase != .active && showsHidden
        NavigationStack(path: $path) {
            TrackerListView(hidden: false, sheet: $sheet, toast: $toast, path: $path,
                            onUnlock: unlockHidden, onHide: hide)
                .id(refreshID)
                .navigationTitle("Sola Tracker")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { sheet = .settings } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { sheet = .newTracker(hidden: false) } label: {
                            Label("New tracker", systemImage: "plus")
                        }
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .tracker(let tracker):
                        TrackerDetailView(tracker: tracker, sheet: $sheet) { unhide(tracker) }
                            .id(refreshID)
                    case .hidden:
                        TrackerListView(hidden: true, sheet: $sheet, toast: $toast, path: $path)
                            .id(refreshID)
                            .navigationTitle("Hidden trackers")
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button { sheet = .newTracker(hidden: true) } label: {
                                        Label("New hidden tracker", systemImage: "plus")
                                    }
                                }
                            }
                    }
                }
        }
        .sheet(item: $sheet) { sheet in
            Group {
            switch sheet {
            case .newTracker(let hidden):
                NewTrackerView(hidden: hidden)
            case .editTracker(let tracker):
                NavigationStack {
                    TrackerEditorView(tracker: tracker, draft: TrackerDraft(tracker: tracker)) { deleted in
                        self.sheet = nil
                        if deleted { delete(tracker) }
                    }
                }
            case .newEntry(let tracker, let day):
                EntryFormView(tracker: tracker, entry: nil, day: day)
            case .editEntry(let entry):
                if let tracker = entry.tracker {
                    EntryFormView(tracker: tracker, entry: entry, day: nil)
                }
            case .settings:
                SettingsView()
            }
            }
            .privacyCover(cover)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                ToastView(toast: toast) {
                    // A replaced toast's timer must not close its successor.
                    if self.toast?.id == toast.id { self.toast = nil }
                } onDetails: { entry in
                    self.toast = nil
                    sheet = .editEntry(entry)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toast.id)
            }
        }
        .animation(.snappy, value: toast?.id)
        .privacyCover(cover)
        .passcodeNeededAlert($passcodeNeeded)
        .onChange(of: showsHidden) { _, shown in
            // Swiping back out of the hidden area drops a toast about a hidden tracker.
            if !shown, toast?.isHidden == true { toast = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app locks the hidden trackers again.
            if phase == .background {
                lockGeneration += 1
                lockHidden()
            }
        }
    }

    private var showsHidden: Bool { path.contains { $0.showsHidden } }

    /// Asks for Face ID / Touch ID, then opens the hidden trackers.
    private func unlockHidden() {
        guard !unlocking else { return }
        unlocking = true
        let generation = lockGeneration
        Task {
            let result = await Unlock.run()
            unlocking = false
            if result == .unavailable { passcodeNeeded = true }
            guard result == .unlocked, generation == lockGeneration else { return }
            sheet = nil
            toast = nil
            path = [.hidden]
        }
    }

    /// Hiding asks for Face ID / Touch ID / passcode every time, so a tracker can't be
    /// hidden on a device that couldn't open it again.
    private func hide(_ tracker: Tracker) {
        guard !unlocking else { return }
        unlocking = true
        Task {
            let result = await Unlock.run(reason: String(localized: "Hide this tracker"))
            unlocking = false
            switch result {
            case .unlocked: withAnimation { tracker.setHidden(true, in: context) }
            case .unavailable: passcodeNeeded = true
            case .cancelled: break
            }
        }
    }

    private func lockHidden() {
        guard let i = path.firstIndex(where: \.showsHidden) else { return }
        path.removeSubrange(i...)
        sheet = nil
        toast = nil
    }

    /// Removes the tracker's screens from the path, keeping everything before them,
    /// so deleting a hidden tracker lands on the hidden list.
    private func popScreens(of tracker: Tracker) {
        if let i = path.firstIndex(of: .tracker(tracker)) { path.removeSubrange(i...) }
    }

    /// Unhide from the detail view: back to the hidden list, with a note where the tracker went.
    private func unhide(_ tracker: Tracker) {
        popScreens(of: tracker)
        withAnimation { tracker.setHidden(false, in: context) }
        toast = Toast(message: String(localized: "Moved to your tracker list"), entry: nil)
    }

    /// Pops back to the list first, so no screen still shows the tracker when it goes away.
    private func delete(_ tracker: Tracker) {
        popScreens(of: tracker)
        toast = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            context.delete(tracker)
            try? context.save()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

/// The list of tracker cards, either the tracker list or the hidden trackers.
/// Separate so it can be re-created to re-run its queries.
struct TrackerListView: View {
    @Environment(\.modelContext) private var context
    /// Trackers open on the first tap. Touch and hold offers "Hide" on the tracker list
    /// and "Unhide" in the hidden trackers.
    let hidden: Bool
    @Query private var trackers: [Tracker]
    @Query private var recent: [Entry]
    @Binding var sheet: ActiveSheet?
    @Binding var toast: Toast?
    @Binding var path: [Route]
    /// Set on the tracker list only: opens the hidden trackers (the Hidden row) and hides a tracker.
    var onUnlock: (() -> Void)?
    var onHide: ((Tracker) -> Void)?

    init(hidden: Bool, sheet: Binding<ActiveSheet?>, toast: Binding<Toast?>, path: Binding<[Route]>,
         onUnlock: (() -> Void)? = nil, onHide: ((Tracker) -> Void)? = nil) {
        self.hidden = hidden
        _sheet = sheet
        _toast = toast
        _path = path
        self.onUnlock = onUnlock
        self.onHide = onHide
        _trackers = Query(Tracker.list(hidden: hidden))
        let since = Day.add(-6, to: Date())
        _recent = Query(filter: #Predicate<Entry> { $0.date >= since })
    }

    var body: some View {
        let counts = countsByTracker
        Group {
            if trackers.isEmpty && hidden {
                ContentUnavailableView {
                    Label("No hidden trackers", systemImage: "eye.slash")
                } description: {
                    Text("Touch and hold a tracker in your list and choose Hide, or create one here.")
                } actions: {
                    Button("Create a hidden tracker") { sheet = .newTracker(hidden: true) }
                        .buttonStyle(.borderedProminent)
                }
            } else if trackers.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text("Nothing to track yet")
                    } icon: {
                        TallyIllustration()
                    }
                } description: {
                    Text("Start from a template like Water or Meditation, or build your own tracker with the fields you need.")
                } actions: {
                    Button("Create a tracker") { sheet = .newTracker(hidden: false) }
                        .buttonStyle(.borderedProminent)
                }
                .safeAreaInset(edge: .bottom) {
                    if let onUnlock {
                        HiddenTrackersRow(action: onUnlock)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                    }
                }
                .background(Color(.systemGroupedBackground))
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        dateLine
                        ForEach(trackers) { tracker in
                            card(tracker, counts: counts[tracker.id] ?? [:])
                                .contextMenu {
                                    if hidden {
                                        Button {
                                            withAnimation { tracker.setHidden(false, in: context) }
                                            toast = Toast(message: String(localized: "Moved to your tracker list"), entry: nil)
                                        } label: {
                                            Label("Unhide", systemImage: "eye")
                                        }
                                    }
                                    Button { sheet = .newEntry(tracker, day: nil) } label: {
                                        Label("Log with details", systemImage: "square.and.pencil")
                                    }
                                    Button { EntryFactory.quickLog(tracker, in: context) } label: {
                                        Label("Log instantly", systemImage: "bolt")
                                    }
                                    Button { sheet = .editTracker(tracker) } label: {
                                        Label("Edit tracker", systemImage: "slider.horizontal.3")
                                    }
                                    if let onHide {
                                        Button { onHide(tracker) } label: {
                                            Label("Hide", systemImage: "eye.slash")
                                        }
                                    }
                                }
                        }
                        if let onUnlock {
                            HiddenTrackersRow(action: onUnlock)
                                .padding(.top, 6)
                        }
                        if hidden {
                            Text("Hidden trackers don't show up in your tracker list, in widgets, in Shortcuts suggestions, on Apple Watch or in the CSV export. They open only with Face ID, Touch ID or your device passcode. Touch and hold one to unhide it.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                                .padding(.top, 6)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 80)
                }
                .background(Color(.systemGroupedBackground))
            }
        }
    }

    private var dateLine: some View {
        Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    @ViewBuilder private func card(_ tracker: Tracker, counts: [Date: Int]) -> some View {
        TrackerCard(tracker: tracker, counts: counts) { plusTapped(tracker) }
            .contentShape(RoundedRectangle(cornerRadius: 16))
            .onTapGesture { path.append(.tracker(tracker)) }
    }

    private var countsByTracker: [UUID: [Date: Int]] {
        var out: [UUID: [Date: Int]] = [:]
        for e in recent {
            guard let id = e.tracker?.id else { continue }
            out[id, default: [:]][e.day, default: 0] += 1
        }
        return out
    }

    private func plusTapped(_ tracker: Tracker) {
        switch tracker.logMode {
        case .form:
            sheet = .newEntry(tracker, day: nil)
        case .quick:
            let entry = EntryFactory.quickLog(tracker, in: context)
            toast = Toast(message: String(localized: "Logged \(tracker.name)"), entry: entry, isHidden: tracker.isHidden)
        }
    }
}
