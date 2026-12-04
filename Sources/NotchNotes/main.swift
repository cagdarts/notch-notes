import AppKit

// One island only: if this app is already running (e.g. started at login), quit this copy.
if let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: id)
       .contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// Accessory: no Dock icon, no menu bar takeover — the island is the whole UI.
app.setActivationPolicy(.accessory)
app.run()
