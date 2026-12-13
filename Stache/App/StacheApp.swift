import SwiftUI

@main
struct StacheApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Stache has no menu bar (agent app), so Settings opens from the status item menu via
        // SettingsWindowController. This scene only exists because an App needs one.
        Settings {
            EmptyView()
        }
    }
}
