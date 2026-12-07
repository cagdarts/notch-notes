import AppKit
import Combine
import SwiftUI

/// Borderless panel that sits on top of the menu bar, over the notch.
/// Non-activating: typing into it does not bring this app to the front.
final class NotchPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    /// ⇧↩ adds a new line in the text being typed; a plain ↩ still saves.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 36 || event.keyCode == 76,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .shift,
           let editor = firstResponder as? NSTextView {
            editor.insertNewlineIgnoringFieldEditor(nil)
            return
        }
        super.sendEvent(event)
    }

    /// The app has no Edit menu (no Dock icon, no menu bar), so the standard editing
    /// shortcuts are routed here to the focused text field.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased()
        let action: Selector?
        switch (mods, key) {
        case (.command, "x"): action = #selector(NSText.cut(_:))
        case (.command, "c"): action = #selector(NSText.copy(_:))
        case (.command, "v"): action = #selector(NSText.paste(_:))
        case (.command, "a"): action = #selector(NSText.selectAll(_:))
        case (.command, "z"): action = Selector(("undo:"))
        case ([.command, .shift], "z"): action = Selector(("redo:"))
        default: action = nil
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        return super.performKeyEquivalent(with: event)
    }
}

/// Owns the panel and handles mouse pass-through and focus hand-off.
///
/// The window keeps one fixed size (big enough for the tallest open island) and is never resized
/// or hidden while opening/closing; resizing or re-ordering the window made the top row blink.
/// Instead, the window ignores the mouse everywhere except over the island itself,
/// so the transparent area never blocks the menu bar or apps below it.
final class NotchPanelController {
    let model: IslandModel
    /// The display this island lives on.
    let displayID: CGDirectDisplayID
    private let panel: NotchPanel
    private var cancellables = Set<AnyCancellable>()
    private var monitors: [Any] = []
    /// App that was frontmost when the island opened; keyboard focus goes back to it on close.
    private var previousApp: NSRunningApplication?

    /// Transparent slack around the open island for its shadow and spring overshoot.
    private let sideMargin: CGFloat = 30
    private let bottomMargin: CGFloat = 44

    init(model: IslandModel, displayID: CGDirectDisplayID, screens: ScreenSettings) {
        self.model = model
        self.displayID = displayID
        panel = NotchPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        // "Hide in Screen Sharing": other apps can't capture the window, but it still shows on this Mac.
        screens.$hidesFromScreenCapture
            .sink { [weak panel] hidden in panel?.sharingType = hidden ? .none : .readOnly }
            .store(in: &cancellables)
        panel.becomesKeyOnlyIfNeeded = false
        panel.ignoresMouseEvents = true
        panel.onCancel = { [weak model] in model?.escape() }

        let host = NSHostingView(
            rootView: IslandView()
                .environmentObject(model)
                .environmentObject(model.store)
                .environmentObject(screens)
        )
        host.sizingOptions = []
        panel.contentView = host

        model.$isOpen
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] open in self?.openStateChanged(open) }
            .store(in: &cancellables)

        // Anything that changes the island's outline changes where the window should take clicks.
        // @Published fires before the value is stored, so look on the next main-queue turn.
        Publishers.Merge4(
            model.$isOpen.map { _ in () },
            model.$openHeight.map { _ in () },
            model.$hidesCollapsedNotes.map { _ in () },
            model.store.$notes.map { _ in () }
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.updateMousePassThrough() }
        .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.screenChanged() }
            .store(in: &cancellables)

        // Mouse monitors need no permission. Global ones see events going to other apps
        // (including while this window ignores the mouse); local ones see events coming to us.
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { [weak self] _ in
            self?.updateMousePassThrough()
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { [weak self] event in
            self?.updateMousePassThrough()
            return event
        }) { monitors.append(m) }
        // Clicking anywhere outside the island closes it.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            guard let self, self.model.isOpen else { return }
            self.model.close()
        }) { monitors.append(m) }
    }

    deinit {
        monitors.forEach(NSEvent.removeMonitor)
    }

    /// Removes the island when its screen is disconnected.
    func tearDown() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        cancellables = []
        if model.isOpen { model.close() }
        panel.orderOut(nil)
    }

    func show() {
        screenChanged()
        panel.orderFrontRegardless()
    }

    private func screenChanged() {
        guard let screen = NotchGeometry.screen(withID: displayID) else { return }
        model.geometry = NotchGeometry(screen: screen)
        model.maxHeight = min(IslandModel.maxHeightLimit, screen.visibleFrame.height - 40)
        model.setHeight(model.openHeight)  // re-clamp a remembered height on a smaller screen

        let g = model.geometry
        let width = max(NotchGeometry.openWidth, g.topWidth) + 2 * sideMargin
        let height = IslandModel.maxHeightLimit + bottomMargin
        let frame = NSRect(
            x: (screen.frame.midX - width / 2).rounded(),
            y: islandTop(on: screen) - height,
            width: width,
            height: height
        )
        if frame != panel.frame { panel.setFrame(frame, display: true) }
        updateMousePassThrough()
    }

    private func openStateChanged(_ open: Bool) {
        if open {
            let front = NSWorkspace.shared.frontmostApplication
            previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
            panel.ignoresMouseEvents = false
            panel.makeKeyAndOrderFront(nil)
        } else {
            returnKeyFocus()
        }
    }

    /// Hand keyboard focus back to the app the user was in, without hiding the window.
    private func returnKeyFocus() {
        guard panel.isKeyWindow else { return }
        panel.resignKey()
        previousApp?.activate()
        previousApp = nil
        // Fallback if the other app did not take key focus back: re-order the window.
        // This can blink once, so it only runs when the gentle path failed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, !self.model.isOpen, self.panel.isKeyWindow else { return }
            self.panel.orderOut(nil)
            self.panel.orderFrontRegardless()
        }
    }

    private func islandTop(on screen: NSScreen) -> CGFloat {
        model.geometry.hasNotch ? screen.frame.maxY : screen.visibleFrame.maxY - 8
    }

    /// The island's current outline in screen coordinates.
    private func islandRect() -> NSRect? {
        guard let screen = NotchGeometry.screen(withID: displayID) else { return nil }
        let g = model.geometry
        let width = model.isOpen ? max(NotchGeometry.openWidth, g.topWidth) : g.topWidth
        let height = model.isOpen ? model.effectiveOpenHeight : g.restHeight(showsStrip: model.showsStrip)
        let top = islandTop(on: screen)
        return NSRect(x: screen.frame.midX - width / 2, y: top - height, width: width, height: height)
    }

    /// Take mouse events only while the pointer is over the island.
    private func updateMousePassThrough() {
        // Never switch mid-drag (e.g. resizing past the island's bottom edge).
        if NSEvent.pressedMouseButtons != 0 && !panel.ignoresMouseEvents { return }
        guard let rect = islandRect() else { return }
        let inside = rect.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation)
        let ignore = !inside
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }
}
