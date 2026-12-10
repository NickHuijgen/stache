import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?
    private var edgeGestureMonitor: EdgeGestureMonitor?
    private let clipStore = ClipStore()
    private lazy var clipboardMonitor = ClipboardMonitor(store: clipStore)

    /// Unit tests run hosted in the app; don't touch the real pasteboard or history file then.
    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }
        let monitor = clipboardMonitor
        let drawer = DrawerController(
            content: DrawerView()
                .environment(clipStore)
                .environment(monitor)
        )
        drawer.onShow = { monitor.refreshAccess() }
        drawerController = drawer
        statusItemController = StatusItemController(onToggle: { drawer.toggle() })

        let edge = EdgeGestureMonitor(drawer: drawer)
        edge.start()
        edgeGestureMonitor = edge

        Task { await clipStore.load() }
        monitor.refreshAccess()
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isRunningTests else { return }
        clipStore.saveSynchronously()
    }
}
