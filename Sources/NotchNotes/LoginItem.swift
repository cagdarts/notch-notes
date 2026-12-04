import ServiceManagement

/// "Open at Login", through the system's login item list (System Settings → General → Login Items).
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Turns the setting on or off. Returns false if the system refused.
    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Notch Notes: login item change failed: \(error)")
        }
        // The user may still need to allow it in System Settings.
        if enabled && SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        return isEnabled == enabled
    }
}
