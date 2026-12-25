import AVFoundation
import AppKit
import Combine
import Speech
import DiveCore
import SwiftUI

/// The floating overlay, fed by the Engine.
struct Pill: View {
    @ObservedObject var engine: Engine
    var body: some View {
        Overlay(state: HUDState(engine), meter: engine.voice.meter, reply: engine.reply)
    }
}

extension HUDState {
    @MainActor init(_ engine: Engine) {
        self.init(status: engine.status, question: engine.question, listening: engine.listening, handsFree: engine.handsFree,
                  running: engine.running, rows: engine.rows.map { HUDState.Line(id: $0.id, text: $0.text) }, talkKey: engine.talkKey.shortcut.short)
    }
}

/// Shows or hides the Dock icon for "Menu bar only". Test runs never have one.
@MainActor func showDockIcon(windowOpen: Bool) {
    let wanted: NSApplication.ActivationPolicy = !testing && MenuBarOnly.dockIcon(on: MenuBarOnly.isOn(), windowOpen: windowOpen) ? .regular : .accessory
    if NSApp.activationPolicy() != wanted { NSApp.setActivationPolicy(wanted) }
}

@MainActor func openAccessibilitySettings() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var engine: Engine!
    private var panel: NSPanel!
    private var item: NSStatusItem!
    private var watch: [Any] = []
    private var bag = Set<AnyCancellable>()
    private let hands = NSMenuItem(title: "Hands-free", action: #selector(toggleHands), keyEquivalent: "")
    private let name = NSMenuItem(title: "Only listen after \"OsmoDive\"", action: #selector(toggleName), keyEquivalent: "")
    private var home: NSWindow!

    func applicationDidFinishLaunching(_: Notification) {
        engine = Engine()
        Usage.start(engine)
        let host = NSHostingController(rootView: Pill(engine: engine))
        host.sizingOptions = .preferredContentSize
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentViewController = host
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        engine.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.place() }.store(in: &bag)

        home = makeHomeWindow(HomeWindow(engine: engine))
        if !home.setFrameUsingName("OsmoDive") { home.center() }
        home.setFrameAutosaveName("OsmoDive")
        // Menu bar only: the Dock icon leaves with the window. A minimized window is not closed and keeps it.
        NotificationCenter.default.publisher(for: NSWindow.willCloseNotification, object: home)
            .sink { _ in MainActor.assumeIsolated { showDockIcon(windowOpen: false) } }.store(in: &bag)
        let bar = NSMenu(), appItem = NSMenuItem(), appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(showHome), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quit OsmoDive", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        bar.addItem(appItem)
        // Without this menu, paste does not work in the key and address fields.
        let editItem = NSMenuItem(), edit = NSMenu(title: "Edit")
        for (name, action, key) in [("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")] {
            edit.addItem(withTitle: name, action: action, keyEquivalent: key)
        }
        editItem.submenu = edit
        bar.addItem(editItem)
        NSApp.mainMenu = bar

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        refreshIcon()
        let menu = NSMenu()
        let hold = Self.header("", symbol: "option"); menu.addItem(hold)
        engine.talkKey.$shortcut.sink { [weak self] s in
            hold.title = "Hold \(s.name) and speak"
            hold.image = NSImage(systemSymbolName: s == .standard ? "option" : "keyboard", accessibilityDescription: nil)
            // The window and the overlay name the shortcut too.
            DispatchQueue.main.async { self?.engine.objectWillChange.send() }
        }.store(in: &bag)
        menu.addItem(Self.header("Any click or key press stops it", symbol: "stop.circle"))
        menu.addItem(.separator())
        hands.target = self; hands.image = NSImage(systemSymbolName: "mic", accessibilityDescription: nil); menu.addItem(hands)
        name.target = self; name.image = NSImage(systemSymbolName: "text.bubble", accessibilityDescription: nil); menu.addItem(name)
        engine.$nameOnly.sink { [name] on in name.state = on ? .on : .off }.store(in: &bag)
        engine.$handsFree.sink { [weak self] on in
            self?.hands.state = on ? .on : .off
            DispatchQueue.main.async { self?.refreshIcon() }
        }.store(in: &bag)
        menu.addItem(.separator())
        menu.addItem(Self.header("Explicit AI permission required", symbol: "hand.raised.fill"))
        menu.addItem(.separator())
        let show = NSMenuItem(title: "Show OsmoDive", action: #selector(showHome), keyEquivalent: ",")
        show.target = self; show.image = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil); menu.addItem(show)
        let access = NSMenuItem(title: "Accessibility Settings…", action: #selector(settings), keyEquivalent: "")
        access.target = self; access.image = NSImage(systemSymbolName: "accessibility", accessibilityDescription: nil); menu.addItem(access)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit OsmoDive", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        if !testing { Updater.shared.attach(menu); Updater.shared.start() }

        StalePermissions.clear(pictures: engine.pictures)
        // Shows Apple's own prompt. Only the owner can turn the switch on.
        let trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        monitor()
        engine.talkKey.start { [weak self] in self?.talk($0) }
        if !trusted { waitForTrust() }
        if !testing, MenuBarOnly.windowAtStart(on: MenuBarOnly.isOn(), trusted: trusted) { showHome() }
    }

    private func waitForTrust() {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            MainActor.assumeIsolated { self?.monitor() }
        }
    }

    private func monitor() {
        watch.forEach(NSEvent.removeMonitor)
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let handler: (NSEvent) -> Void = { [weak self] e in MainActor.assumeIsolated { self?.saw(e) } }
        watch = [NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) as Any,
                 NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { e in handler(e); return e } as Any]
    }

    private func saw(_ e: NSEvent) {
        if Input.isOurs(e) { return }
        // Synthetic events from other processes (including AI agents or automation tools) are never accepted as owner input.
        guard let cg = e.cgEvent, AgentPermission.isHardwareEvent(sourcePID: cg.getIntegerValueField(.eventSourceUnixProcessID)) else { return }
        if engine.talkKey.saw(e) { return }
        if engine.eyes, e.type == .leftMouseDown { engine.gaze.clicked(cg.location) }
        engine.touched(escape: e.type == .keyDown && e.keyCode == 53)
    }

    private func talk(_ a: TalkPress.Action) {
        switch a {
        case .start: engine.keyDown()
        case .stop: engine.keyUp()
        case .toggleHandsFree: toggleHands()
        case .none: break
        }
    }

    /// A line in the menu that explains and does nothing.
    private static func header(_ title: String, symbol: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.isEnabled = false
        return item
    }

    /// The menu bar mark, the app icon's bars and dot: bars light up while you hold the key, the dot opens to a ring
    /// in hands-free, and three dots show while it works.
    private func refreshIcon() {
        let (lit, dot, label): (Bool, Mark.Dot, String) = engine.listening ? (true, .solid, "OsmoDive, listening") : engine.running ? (false, .three, "OsmoDive, working")
            : engine.handsFree ? (true, .ring, "OsmoDive, hands-free") : (false, .solid, "OsmoDive")
        guard item.button?.image?.accessibilityDescription != label else { return }
        item.button?.image = Mark.menuBar(bars: lit, dot: dot, label: label)
    }

    private var asked: String?

    private func place() {
        refreshIcon()
        // VoiceOver reads a new question out loud, since the overlay never takes focus.
        if let q = engine.question, q != asked {
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: "OsmoDive asks: \(q)", .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        asked = engine.question
        panel.ignoresMouseEvents = engine.question == nil
        guard engine.visible else { return panel.orderOut(nil) }
        panel.layoutIfNeeded()
        let area = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 28))
        panel.orderFrontRegardless()
    }

    @objc private func toggleHands() {
        // A connected voice model takes the double tap only when explicitly permitted. Hands-free in the window stays OsmoDive's own speech.
        if VoiceChoice.saved.provider != .local, !engine.handsFree {
            if engine.voiceAgentEnabled && engine.aiEnabled {
                return VoiceLink.shared.toggle(engine)
            }
            return engine.finish("Third-party voice agents require explicit permission in Settings.")
        }
        engine.setHandsFree(!engine.handsFree)
    }
    @objc private func toggleName() { engine.nameOnly.toggle() }
    @objc private func settings() { openAccessibilitySettings() }
    @objc private func showHome() { showDockIcon(windowOpen: true); bringForward(); home.makeKeyAndOrderFront(nil) }
    /// The Dock icon, Spotlight or Launchpad, while Dive is already open.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { showHome(); return false }
    func applicationWillTerminate(_: Notification) { VoiceLink.shared.stop(nil); engine.shutdown(); Usage.finish() }
}

let testing = false
let app = NSApplication.shared
#if DEBUG
if CommandLine.arguments.contains(where: { $0.hasPrefix("--render-ui") }) {
    app.setActivationPolicy(.prohibited)
    DispatchQueue.main.async { MainActor.assumeIsolated { UIRender.run() } }
    app.run()
}
#endif
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
MainActor.assumeIsolated { showDockIcon(windowOpen: false) }
app.run()
