import AppKit

/// Owns the menu bar icon. Left click toggles the drawer; right click (or ⌃-click) shows a small menu.
@MainActor
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let onToggle: @MainActor () -> Void

    private lazy var menu: NSMenu = {
        let menu = NSMenu()
        let quit = NSMenuItem(title: "Quit Stash", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        return menu
    }()

    init(onToggle: @escaping @MainActor () -> Void) {
        self.onToggle = onToggle
        super.init()

        guard let button = statusItem.button else { return }
        let image = NSImage(systemSymbolName: "tray.and.arrow.down", accessibilityDescription: "Stash")
        image?.isTemplate = true
        button.image = image
        button.target = self
        button.action = #selector(handleClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if wantsMenu {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY + 4), in: sender)
        } else {
            onToggle()
        }
    }
}
