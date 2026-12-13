import Observation
import ServiceManagement

/// Launch at login via `SMAppService.mainApp` (SPEC §3). Works best when Stache runs from
/// /Applications (`make install`), so the registered path stays stable.
///
/// One shared, observable state for the status item menu and the Settings window, so both always
/// show the same value. The real state lives in macOS (it can also change in System Settings →
/// Login Items), so it is re-read on every change, when the menu opens and when Settings becomes key.
@Observable
@MainActor
final class LaunchAtLogin {
    static let shared = LaunchAtLogin()

    /// Registered and allowed to run.
    private(set) var isEnabled = false
    /// Registered, but the user still has to allow it in System Settings → Login Items.
    private(set) var needsApproval = false

    /// What a toggle shows: on once the user asked for it, even while approval is pending.
    var isOn: Bool { isEnabled || needsApproval }

    private init() {
        refresh()
    }

    func refresh() {
        let status = SMAppService.mainApp.status
        let enabled = status == .enabled
        let approval = status == .requiresApproval
        // Assign only on change, so observers don't redraw for nothing.
        if isEnabled != enabled { isEnabled = enabled }
        if needsApproval != approval { needsApproval = approval }
    }

    func setEnabled(_ enabled: Bool) throws {
        defer { refresh() }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
