import AppKit

/// Which screens show an island. Screens are remembered by name, so an external display
/// keeps its setting when it is unplugged and plugged back in. New screens are on by default.
final class ScreenSettings: ObservableObject {
    private static let key = "hiddenScreens"
    private static let captureKey = "hidesFromScreenCapture"

    /// Keep the island out of screen sharing, recordings and screenshots (window sharing type .none).
    @Published var hidesFromScreenCapture: Bool {
        didSet { UserDefaults.standard.set(hidesFromScreenCapture, forKey: Self.captureKey) }
    }

    /// Names of screens the user turned off.
    @Published private(set) var hidden: Set<String>
    /// Names of the screens connected now, in system order.
    @Published private(set) var connected: [String] = []

    init() {
        hidden = Set(UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
        // On by default: notes stay private when the screen is shared.
        hidesFromScreenCapture = UserDefaults.standard.object(forKey: Self.captureKey) as? Bool ?? true
        refresh()
    }

    func refresh() {
        let names = NSScreen.screens.map(\.localizedName)
        if names != connected { connected = names }
    }

    func isShown(_ name: String) -> Bool { !hidden.contains(name) }

    /// The last screen that shows an island can't be turned off.
    func canHide(_ name: String) -> Bool {
        connected.filter(isShown).count > 1 || !isShown(name)
    }

    func setShown(_ name: String, _ shown: Bool) {
        if shown {
            hidden.remove(name)
        } else {
            guard canHide(name) else { return }
            hidden.insert(name)
        }
        UserDefaults.standard.set(hidden.sorted(), forKey: Self.key)
    }
}
