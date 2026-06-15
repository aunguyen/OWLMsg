import Foundation
import ServiceManagement

/// Wraps `SMAppService.mainApp` for the "Launch at login" toggle.
enum LoginItemManager {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Toggles the login item; returns the resulting enabled state.
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("OWLMsg login-item change failed: \(error.localizedDescription)")
        }
        return isEnabled
    }
}
