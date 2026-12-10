import AppKit

/// Borderless, non-activating panel that sits at status-bar level on every Space.
final class DrawerPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: true
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
    }

    // Needed so the scratchpad can take typing later.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
