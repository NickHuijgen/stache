import AppKit
import SwiftUI

/// Creates the drawer panel once and shows/hides it. Animation, gestures and
/// the other closing behaviours arrive in M1.
@MainActor
final class DrawerController {
    nonisolated static let maxWidth: CGFloat = 1100
    nonisolated static let heightFraction: CGFloat = 0.4

    private lazy var panel: DrawerPanel = {
        let panel = DrawerPanel(contentRect: .zero)
        panel.contentView = NSHostingView(rootView: DrawerView())
        return panel
    }()

    var isVisible: Bool { panel.isVisible }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        guard let screen = Self.screenUnderPointer() else { return }
        let frame = Self.drawerFrame(screenFrame: screen.frame, visibleFrame: screen.visibleFrame)
        panel.setFrame(frame, display: false)
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        panel.orderOut(nil)
    }

    private static func screenUnderPointer() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    /// Pure layout: full width up to `maxWidth`, centred, hanging from just below the menu bar.
    nonisolated static func drawerFrame(
        screenFrame: NSRect,
        visibleFrame: NSRect,
        maxWidth: CGFloat = maxWidth,
        heightFraction: CGFloat = heightFraction
    ) -> NSRect {
        let width = min(screenFrame.width, maxWidth)
        let height = (screenFrame.height * heightFraction).rounded()
        let x = (screenFrame.midX - width / 2).rounded()
        let top = visibleFrame.maxY
        return NSRect(x: x, y: top - height, width: width, height: height)
    }
}
