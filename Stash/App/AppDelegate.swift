import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let drawer = DrawerController()
        drawerController = drawer
        statusItemController = StatusItemController(onToggle: { drawer.toggle() })
    }
}
