import AppKit

/// Menu bar icon. Its menu has the same commands as the island's right-click menu.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let screens: ScreenSettings
    private let isOpen: () -> Bool
    private let toggle: () -> Void
    private let openFolder: () -> Void
    private let resetHeight: () -> Void

    init(
        screens: ScreenSettings,
        isOpen: @escaping () -> Bool,
        toggle: @escaping () -> Void,
        openFolder: @escaping () -> Void,
        resetHeight: @escaping () -> Void
    ) {
        self.screens = screens
        self.isOpen = isOpen
        self.toggle = toggle
        self.openFolder = openFolder
        self.resetHeight = resetHeight
        super.init()

        let image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Notch Notes")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "Notch Notes"

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    /// Rebuilt each time it opens, so the open state and screen list are current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggleItem = add(to: menu, isOpen() ? "Close Notes" : "Open Notes", #selector(toggleAction), key: "n")
        toggleItem.keyEquivalentModifierMask = [.option, .shift]
        menu.addItem(.separator())
        add(to: menu, "Open Notes Folder", #selector(folderAction))
        add(to: menu, "Reset Height", #selector(resetAction))

        screens.refresh()
        if screens.connected.count > 1 {
            let showOn = NSMenuItem(title: "Show On", action: nil, keyEquivalent: "")
            let sub = NSMenu()
            for name in screens.connected {
                let screenItem = add(to: sub, name, #selector(screenAction(_:)))
                screenItem.representedObject = name
                screenItem.state = screens.isShown(name) ? .on : .off
                screenItem.isEnabled = screens.canHide(name)
            }
            sub.autoenablesItems = false
            showOn.submenu = sub
            menu.addItem(showOn)
        }

        add(to: menu, "Hide in Screen Sharing", #selector(captureAction)).state = screens.hidesFromScreenCapture ? .on : .off
        add(to: menu, "Open at Login", #selector(loginAction)).state = LoginItem.isEnabled ? .on : .off

        menu.addItem(.separator())
        add(to: menu, "Quit Notch Notes", #selector(quitAction), key: "q")
    }

    @discardableResult
    private func add(to menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let menuItem = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        menuItem.target = self
        return menuItem
    }

    @objc private func toggleAction() { toggle() }
    @objc private func folderAction() { openFolder() }
    @objc private func resetAction() { resetHeight() }
    @objc private func captureAction() { screens.hidesFromScreenCapture.toggle() }
    @objc private func loginAction() { LoginItem.set(!LoginItem.isEnabled) }
    @objc private func quitAction() { NSApp.terminate(nil) }

    @objc private func screenAction(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        screens.setShown(name, !screens.isShown(name))
    }
}
