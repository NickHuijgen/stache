import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?
    private var edgeGestureMonitor: EdgeGestureMonitor?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let drawer = DrawerController()
        drawerController = drawer
        statusItemController = StatusItemController(onToggle: { drawer.toggle() })

        let edge = EdgeGestureMonitor(drawer: drawer)
        edge.start()
        edgeGestureMonitor = edge
    }
}
