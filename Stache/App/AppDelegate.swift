import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?
    private var edgeGestureMonitor: EdgeGestureMonitor?
    private let clipStore = ClipStore(images: ImageFileStore(directory: ImageFileStore.defaultDirectory))
    private lazy var clipboardMonitor = ClipboardMonitor(store: clipStore)
    private var scratchpad: ScratchpadDocument?
    private var settingsWindow: SettingsWindowController?

    /// Unit tests run hosted in the app; don't touch the real pasteboard, history or scratchpad files then.
    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }

        let monitor = clipboardMonitor
        let scratchpad = ScratchpadDocument()
        self.scratchpad = scratchpad
        Task { await scratchpad.start() }

        let editSession = ClipEditSession(store: clipStore) { text, clipID in
            ClipboardWriter.copyPlain(text)
            monitor.didWrite(clipID: clipID)
        }
        let drawer = DrawerController(
            content: DrawerView()
                .environment(clipStore)
                .environment(monitor)
                .environment(editSession)
                .environment(scratchpad)
        )
        drawer.onShow = { monitor.refreshAccess() }
        drawer.onHide = {
            editSession.end()
            Task { await scratchpad.save() }
        }
        drawerController = drawer
        let store = clipStore
        let settings = SettingsWindowController(clearHistory: { store.clearHistory() })
        settingsWindow = settings
        let statusItem = StatusItemController(
            onToggle: { drawer.toggle() },
            onOpenSettings: {
                drawer.hide()
                settings.show()
            }
        )
        statusItemController = statusItem
        // Keep the menu bar icon in sync when "Pause capturing" changes in Settings.
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { statusItem.updateIcon() }
        }

        let edge = EdgeGestureMonitor(drawer: drawer)
        edge.start()
        edgeGestureMonitor = edge

        Task { await clipStore.load() }
        monitor.refreshAccess()
        drawer.prewarm()

        // `open -a Stache --args --settings` opens Settings directly (handy for testing).
        if CommandLine.arguments.contains("--settings") { settings.show() }
        #if DEBUG
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshot-settings"),
           CommandLine.arguments.indices.contains(flag + 1) {
            let directory = URL(filePath: CommandLine.arguments[flag + 1])
            Task { await settings.snapshotTabs(to: directory) }
        }
        #endif
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isRunningTests else { return }
        if AppSettings.clearHistoryOnQuit() { clipStore.clearHistory() }
        clipStore.saveSynchronously()
        scratchpad?.saveSynchronously()
    }
}
