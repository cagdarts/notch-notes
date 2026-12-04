import AppKit
import Carbon.HIToolbox
import Combine

/// One island per screen. They share the note store; only one is open at a time.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = NoteStore()
    private let screens = ScreenSettings()
    private var islands: [NotchPanelController] = []
    private var islandSubscriptions: [CGDirectDisplayID: Set<AnyCancellable>] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var hotKey: HotKey?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        syncScreens()
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.syncScreens() }
            .store(in: &cancellables)
        // "Show On" in the top row's menu. @Published fires before the value is stored.
        screens.$hidden
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.syncScreens() }
            .store(in: &cancellables)

        // ⌥⇧N toggles the island on the screen under the pointer, from any app.
        hotKey = HotKey(keyCode: UInt32(kVK_ANSI_N), modifiers: UInt32(optionKey | shiftKey)) { [weak self] in
            self?.toggleIsland()
        }

        statusItem = StatusItemController(
            screens: screens,
            isOpen: { [weak self] in self?.islands.contains { $0.model.isOpen } ?? false },
            toggle: { [weak self] in self?.toggleIsland() },
            openFolder: { [weak self] in
                guard let self else { return }
                NSWorkspace.shared.open(self.store.directory)
            },
            resetHeight: { [weak self] in self?.islands.forEach { $0.model.resetHeight() } }
        )
    }

    /// Closes the open island, or opens the one on the screen under the pointer.
    private func toggleIsland() {
        if let open = islands.first(where: { $0.model.isOpen }) {
            open.model.close()
        } else {
            islandUnderMouse()?.model.open()
        }
    }

    /// Launching the app again (Spotlight, Finder, Launchpad) while it runs opens the island.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !islands.contains(where: { $0.model.isOpen }) { islandUnderMouse()?.model.open() }
        return false
    }

    private func islandUnderMouse() -> NotchPanelController? {
        let id = NotchGeometry.screenUnderMouse().flatMap(NotchGeometry.displayID(of:))
        return islands.first { $0.displayID == id } ?? islands.first
    }

    /// Adds an island for each shown screen and removes islands whose screen went away
    /// or was turned off. Islands that stay are kept as they are, so they don't blink.
    private func syncScreens() {
        screens.refresh()
        let all = NSScreen.screens.compactMap { screen in
            NotchGeometry.displayID(of: screen).map { ($0, screen) }
        }
        // If every connected screen is turned off (e.g. only a hidden display is plugged in), show all.
        let shown = all.filter { screens.isShown($0.1.localizedName) }
        let current = shown.isEmpty ? all : shown
        let ids = Set(current.map(\.0))

        for island in islands where !ids.contains(island.displayID) {
            island.tearDown()
            islandSubscriptions[island.displayID] = nil
        }
        islands.removeAll { !ids.contains($0.displayID) }

        for (id, screen) in current where !islands.contains(where: { $0.displayID == id }) {
            let model = IslandModel(store: store, screen: screen)
            let island = NotchPanelController(model: model, displayID: id, screens: screens)
            islands.append(island)
            observe(island)
            island.show()
        }
    }

    private func observe(_ island: NotchPanelController) {
        var subs = Set<AnyCancellable>()
        // Opening one island closes the others (a click on another screen's island
        // goes to that window, so the global click-outside monitor doesn't see it).
        island.model.$isOpen
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self, weak island] _ in
                guard let self, let island else { return }
                for other in self.islands where other !== island && other.model.isOpen {
                    other.model.close()
                }
            }
            .store(in: &subs)
        // The privacy eye applies to every screen.
        island.model.$hidesCollapsedNotes
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self, weak island] hidden in
                guard let self, let island else { return }
                for other in self.islands where other !== island && other.model.hidesCollapsedNotes != hidden {
                    other.model.hidesCollapsedNotes = hidden
                }
            }
            .store(in: &subs)
        islandSubscriptions[island.displayID] = subs
    }
}
