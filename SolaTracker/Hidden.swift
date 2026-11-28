import LocalAuthentication
import SwiftData
import SwiftUI
import WidgetKit

enum Unlock {
    enum Result {
        case unlocked
        /// Cancelled or failed. Stays silent.
        case cancelled
        /// The device has no passcode, so hidden trackers can't be opened or hidden.
        case unavailable
    }

    /// Face ID or Touch ID, with the device passcode as fallback. `reason` is shown under Touch ID and the passcode.
    static func run(reason: String = String(localized: "Show hidden trackers")) async -> Result {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return (error as? LAError)?.code == .passcodeNotSet ? .unavailable : .cancelled
        }
        let ok = (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication,
                                                localizedReason: reason)) ?? false
        return ok ? .unlocked : .cancelled
    }
}

extension Tracker {
    /// Moves the tracker out of (or back into) the tracker list, widgets, Shortcuts suggestions and the watch.
    /// An unhidden tracker goes to the end of the list.
    @MainActor func setHidden(_ hidden: Bool, in context: ModelContext) {
        if isHidden && !hidden {
            let all = (try? context.fetch(FetchDescriptor<Tracker>())) ?? []
            order = (all.map(\.order).max() ?? 0) + 1
        }
        isHidden = hidden
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        WatchBridge.shared.pushContext()
    }
}

extension View {
    /// Covers the screen, so hidden trackers don't show up in the app switcher.
    func privacyCover(_ on: Bool) -> some View {
        overlay {
            if on { Color(.systemGroupedBackground).ignoresSafeArea() }
        }
    }
}

/// The way into the hidden trackers: always the last item of the tracker list, also when it's empty.
/// It never depends on the data (no count, no badge), so it doesn't reveal whether anything is hidden.
/// Styled as a plain cell, not a tracker card, so a tracker named "Hidden" can't be mistaken for it.
struct HiddenTrackersRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "eye.slash")
                    .frame(width: 24)
                Text("Hidden")
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Hidden trackers"))
        .accessibilityHint(Text("Asks for Face ID, Touch ID or your passcode."))
        .accessibilityAddTraits(.isButton)
    }
}

extension View {
    /// The one message for a device without a passcode, shown when opening Hidden and when hiding.
    func passcodeNeededAlert(_ isPresented: Binding<Bool>) -> some View {
        alert("Hidden trackers need a passcode", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Set a passcode in Settings > Face ID & Passcode. Trackers you hid earlier show up again once a passcode is set.")
        }
    }
}
