import AppKit
import DiveCore
import SwiftUI

/// Private mode for the Mac app: the switch, and what changes when it does.
@MainActor final class PrivacyMode: ObservableObject {
    static let shared = PrivacyMode()

    @Published private(set) var isOn = Privacy.current

    func set(_ on: Bool) {
        if !on {
            if let cg = NSApp.currentEvent?.cgEvent {
                guard AgentPermission.isHardwareEvent(sourcePID: cg.getIntegerValueField(.eventSourceUnixProcessID)) else { return }
            } else {
                let recentMouse = min(
                    CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .leftMouseDown),
                    CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .leftMouseUp)
                )
                let recentKey = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
                guard min(recentMouse, recentKey) < 1.0 else { return }
            }
        }
        let was = isOn
        UserDefaults.standard.set(on, forKey: Privacy.key)
        isOn = Privacy.current
        guard isOn != was else { return }
        Usage.refresh()
        Updater.shared.refresh()
        // Claude Code reads its quiet setting when it starts, so the warm sessions start again with the new one.
        Usage.engine?.restartAI()
    }
}

/// The master switch above the usage data switch.
struct PrivacyToggle: View {
    @ObservedObject private var privacy = PrivacyMode.shared
    var body: some View {
        ToggleRow(title: Privacy.title, symbol: "lock.shield.fill", tint: .dive,
                  detail: Privacy.forced() ? "On: OSMODIVE_PRIVATE is set." : Privacy.note,
                  isOn: Binding(get: { privacy.isOn }, set: { privacy.set($0) }))
            .disabled(Privacy.forced())
        RowDivider()
    }
}
