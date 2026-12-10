import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?
    private var edgeGestureMonitor: EdgeGestureMonitor?
    private let clipStore = ClipStore()
    private lazy var clipboardMonitor = ClipboardMonitor(store: clipStore)
    private var scratchpad: ScratchpadDocument?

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

        let drawer = DrawerController(
            content: DrawerView()
                .environment(clipStore)
                .environment(monitor)
                .environment(scratchpad)
        )
        drawer.onShow = { monitor.refreshAccess() }
        drawer.onHide = { Task { await scratchpad.save() } }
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
        scratchpad?.saveSynchronously()
    }
}
