import AppKit
import SwiftUI

/// Native preferences window: icon tabs in the toolbar (`NSTabViewController.tabStyle = .toolbar`,
/// `toolbarStyle = .preference`), each pane a SwiftUI view, and the window resizing to fit the pane.
/// Stache is an agent app without a menu bar, so the SwiftUI `Settings` scene can't be opened
/// reliably; an AppKit-owned window can (decision 029).
@MainActor
final class SettingsWindowController {
    private let clearHistory: @MainActor () -> Void
    private var window: NSWindow?

    init(clearHistory: @escaping @MainActor () -> Void) {
        self.clearHistory = clearHistory
    }

    private var keyObserver: NSObjectProtocol?

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        LaunchAtLogin.shared.refresh()
        // Called from the status item menu: wait until the menu has closed, otherwise activation
        // can be refused and the window ends up behind other apps (lesson 016).
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                // Raise the window even if activation is declined (cooperative activation, macOS 14+),
                // then ask to become the active app so it also gets keyboard focus.
                window.orderFrontRegardless()
                window.makeKey()
                NSApp.activate()
            }
        }
    }

    /// Renders one Settings tab to an image without showing the window or activating the app, for
    /// the review copy's `settings` command (decision 050). `tab` is the tab's label, any case.
    func render(tab: String) async -> NSBitmapImageRep? {
        let window = self.window ?? makeWindow()
        self.window = window
        guard let tabs = window.contentViewController as? NSTabViewController,
              let index = tabs.tabViewItems.firstIndex(where: { $0.label.lowercased() == tab.lowercased() })
        else { return nil }
        tabs.selectedTabViewItemIndex = index
        (tabs as? SettingsTabViewController)?.fitWindowToSelectedPane(animate: false)
        try? await Task.sleep(for: .milliseconds(300))
        guard let frameView = window.contentView?.superview else { return nil }
        frameView.layoutSubtreeIfNeeded()
        guard let rep = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) else { return nil }
        frameView.cacheDisplay(in: frameView.bounds, to: rep)
        return rep
    }

    #if DEBUG
    /// Debug aid: renders every tab (including title bar and toolbar) to PNGs in `directory`.
    /// Run with `--snapshot-settings <dir>`. Used to check the layout without Screen Recording permission.
    func snapshotTabs(to directory: URL) async {
        show()
        guard let window, let tabs = window.contentViewController as? NSTabViewController else { return }
        for (index, item) in tabs.tabViewItems.enumerated() {
            tabs.selectedTabViewItemIndex = index
            try? await Task.sleep(for: .milliseconds(600))
            guard let frameView = window.contentView?.superview else { continue }
            frameView.layoutSubtreeIfNeeded()
            guard let rep = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) else { continue }
            frameView.cacheDisplay(in: frameView.bounds, to: rep)
            let url = directory.appending(path: "settings-\(item.label.lowercased()).png")
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
        }
    }
    #endif

    private func makeWindow() -> NSWindow {
        let tabs = SettingsTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.crossfade, .allowUserInteraction]
        tabs.canPropagateSelectedChildViewControllerTitle = true

        addPane(to: tabs, title: "General", symbol: "gearshape", GeneralSettings())
        addPane(to: tabs, title: "Clipboard", symbol: "doc.on.clipboard", ClipboardSettings(clearHistory: clearHistory))
        addPane(to: tabs, title: "Notes", symbol: "square.and.pencil", ScratchpadSettings())

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        tabs.fitWindowToSelectedPane(animate: false)
        window.center()
        // Re-read state kept outside UserDefaults (login item) whenever Settings comes forward,
        // e.g. after changing it in System Settings or from the menu bar icon.
        keyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
        ) { _ in
            MainActor.assumeIsolated { LaunchAtLogin.shared.refresh() }
        }
        return window
    }

    private func addPane(to tabs: NSTabViewController, title: String, symbol: String, _ view: some View) {
        // The window is sized by SettingsTabViewController, not by the hosting controller.
        let controller = NSHostingController(rootView: AnyView(view))
        controller.sizingOptions = []
        controller.title = title
        let item = NSTabViewItem(viewController: controller)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        tabs.addTabViewItem(item)
    }
}

/// Toolbar-style tabs that resize the window to the selected pane, keeping the top edge in
/// place (NSTabViewController doesn't do this by itself).
final class SettingsTabViewController: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        fitWindowToSelectedPane(animate: view.window?.isVisible == true)
    }

    func fitWindowToSelectedPane(animate: Bool) {
        guard let window = view.window,
              let pane = tabViewItems[safe: selectedTabViewItemIndex]?.viewController
                as? NSHostingController<AnyView>
        else { return }
        // Ask SwiftUI for the pane's ideal size; the hosting view's fittingSize reflects the
        // tab container instead, so the window would never shrink.
        let size = pane.sizeThatFits(in: NSSize(width: SettingsLayout.width, height: 10_000))
        guard size.width > 0, size.height > 0 else { return }
        let target = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        var frame = window.frame
        frame.origin.y += frame.height - target.height
        frame.size = target.size
        window.setFrame(frame, display: true, animate: animate)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
