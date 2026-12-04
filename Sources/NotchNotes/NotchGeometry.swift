import AppKit

/// Where the island lives on a given screen, measured from the hardware notch when there is one.
struct NotchGeometry: Equatable {
    /// Width of the camera housing (0 on screens without a notch).
    var notchWidth: CGFloat
    /// Height of the top row: the notch / menu bar height.
    var topHeight: CGFloat
    var hasNotch: Bool

    static let wingWidth: CGFloat = 36
    static let pillWidth: CGFloat = 220
    static let stripHeight: CGFloat = 30
    static let openWidth: CGFloat = 520

    /// Width of the always-visible top row: notch + one small wing on each side
    /// (privacy eye on the left, open/close on the right).
    var topWidth: CGFloat {
        hasNotch ? notchWidth + 2 * Self.wingWidth : Self.pillWidth
    }

    /// Closed height. The strip under the notch only appears when something is pinned.
    func restHeight(showsStrip: Bool) -> CGFloat { topHeight + (showsStrip ? Self.stripHeight : 0) }

    /// Stable id of a display, used to match a panel to its screen across screen changes.
    static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    static func screen(withID id: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { displayID(of: $0) == id }
    }

    /// Screen under the mouse pointer: where the hotkey opens the island.
    static func screenUnderMouse() -> NSScreen? {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(p) } ?? NSScreen.main
    }

    init(notchWidth: CGFloat, topHeight: CGFloat, hasNotch: Bool) {
        self.notchWidth = notchWidth
        self.topHeight = topHeight
        self.hasNotch = hasNotch
    }

    init(screen: NSScreen) {
        let inset = screen.safeAreaInsets.top
        if inset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            self.init(notchWidth: max(width, 120), topHeight: inset, hasNotch: true)
        } else {
            let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
            self.init(notchWidth: 0, topHeight: max(min(menuBar, 32), 28), hasNotch: false)
        }
    }
}
