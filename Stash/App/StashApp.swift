import SwiftUI

@main
struct StashApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Stash has no menu bar (agent app), so Settings opens from the status item menu via
        // SettingsWindowController. This scene only exists because an App needs one.
        Settings {
            EmptyView()
        }
    }
}
