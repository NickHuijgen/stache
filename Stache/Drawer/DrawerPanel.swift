import AppKit

/// Borderless, non-activating panel that sits at status-bar level on every Space.
final class DrawerPanel: NSPanel {
    /// Called when the panel loses key status (click elsewhere, app switch, Space change).
    var onResignKey: (() -> Void)?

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
        animationBehavior = .none
    }

    // Needed so the scratchpad can take typing.
    // The review copy is never key, so it can't take the user's keystrokes (decision 047).
    override var canBecomeKey: Bool { !StacheInstance.isReview }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}
