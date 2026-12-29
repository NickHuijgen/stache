import AppKit

/// Owns the menu bar icon. Left click toggles the drawer; right click (or ⌃-click) shows a menu
/// with Settings…, Launch at Login, Pause Capturing and Quit.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let onToggle: @MainActor () -> Void
    private let onOpenSettings: @MainActor () -> Void

    private let launchItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause Capturing", action: #selector(togglePause), keyEquivalent: "")

    private lazy var menu: NSMenu = {
        let menu = NSMenu()
        menu.delegate = self
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        for item in [settings, launchItem, pauseItem] {
            item.target = self
        }
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(launchItem)
        menu.addItem(pauseItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Stache", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }()

    init(onToggle: @escaping @MainActor () -> Void, onOpenSettings: @escaping @MainActor () -> Void) {
        self.onToggle = onToggle
        self.onOpenSettings = onOpenSettings
        super.init()

        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateIcon()
    }

    /// The mustache (decision 053), drawn as a template so it follows the menu bar's appearance.
    /// Wide and flat, so the item is wider than a square one. Dimmed while capturing is paused.
    private static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 26, height: 16), flipped: false) { rect in
            NSColor.black.setFill()
            let path = MustacheShape.path(in: rect.insetBy(dx: 1, dy: 0))
            let context = NSGraphicsContext.current?.cgContext
            context?.addPath(path)
            context?.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }()

    func updateIcon() {
        let paused = AppSettings.capturePaused()
        Self.icon.accessibilityDescription = paused ? "Stache (paused)" : "Stache"
        statusItem.button?.image = Self.icon
        statusItem.button?.appearsDisabled = paused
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

    func menuNeedsUpdate(_ menu: NSMenu) {
        LaunchAtLogin.shared.refresh()
        launchItem.state = LaunchAtLogin.shared.isOn ? .on : .off
        pauseItem.state = AppSettings.capturePaused() ? .on : .off
    }

    @objc private func openSettings() {
        onOpenSettings()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try LaunchAtLogin.shared.setEnabled(!LaunchAtLogin.shared.isOn)
        } catch {
            NSSound.beep()
        }
        if LaunchAtLogin.shared.needsApproval { LaunchAtLogin.openLoginItemsSettings() }
    }

    @objc private func togglePause() {
        AppSettings.setCapturePaused(!AppSettings.capturePaused())
        updateIcon()
    }
}
