import AppKit
import OSLog
import SwiftUI

/// Owns the drawer panel: positioning, slide animation and the key/click closing behaviours.
/// Swipe gestures (open and close) live in `EdgeGestureMonitor`.
///
/// The panel itself never moves while visible. The rounded material "sheet" slides
/// inside the (transparent) panel, so the animation can't spill onto a screen
/// stacked above this one.
@MainActor
final class DrawerController {
    nonisolated static let heightFraction: CGFloat = 0.4
    nonisolated static let cornerRadius: CGFloat = 14
    nonisolated static let animationDuration: TimeInterval = 0.18
    /// Ignore a "show" this soon after an automatic hide, so clicking the menu bar
    /// icon while open (which may first resign key) doesn't reopen the drawer.
    nonisolated static let reopenDebounce: TimeInterval = 0.3

    private enum State { case hidden, showing, shown, hiding }

    /// Open latency (budget: < 100 ms from trigger to first frame, see CLAUDE.md). Visible in Instruments
    /// (os_signpost, category "Drawer") and in Console / `log show` as a debug message.
    private static let signposter = OSSignposter(subsystem: "app.stache.Stache", category: "Drawer")
    private static let logger = Logger(subsystem: "app.stache.Stache", category: "Drawer")

    private let panel: DrawerPanel
    private let sheet: NSVisualEffectView
    private var state: State = .hidden
    private var lastAutoHide: Date = .distantPast

    private var keyMonitor: Any?
    private var clickOutsideMonitor: Any?

    /// Called each time the drawer starts opening (e.g. to re-check pasteboard access).
    var onShow: (@MainActor () -> Void)?

    /// Called when the drawer starts closing (e.g. to save the scratchpad).
    var onHide: (@MainActor () -> Void)?

    /// Sees every key press in the drawer before its views do (e.g. note shortcuts).
    /// Return `true` to consume the event.
    var onKeyDown: (@MainActor (NSEvent) -> Bool)?
    /// Esc goes here first; returning true means something smaller than the drawer closed.
    var onEscape: (@MainActor () -> Bool)?

    /// - Parameter content: the drawer's SwiftUI content. It receives `\.closeDrawer` in its environment.
    init(content: some View) {
        panel = DrawerPanel(contentRect: .zero)

        let container = NSView()
        container.wantsLayer = true
        panel.contentView = container

        sheet = NSVisualEffectView()
        sheet.material = .popover
        sheet.blendingMode = .behindWindow
        sheet.state = .active
        sheet.maskImage = Self.bottomRoundedMask(radius: Self.cornerRadius)
        container.addSubview(sheet)

        if StacheInstance.isReview {
            // The review copy (decision 047) sits among normal windows, behind the user's, and stays
            // open until told otherwise: it is driven and captured from inside (`ReviewAutomation`).
            panel.level = .normal
        } else {
            panel.onResignKey = { [weak self] in self?.hide(automatic: true) }
        }

        let close = CloseDrawerAction { [weak self] in self?.hide() }
        let host = NSHostingView(rootView: content.environment(\.closeDrawer, close))
        host.autoresizingMask = [.width, .height]
        sheet.addSubview(host)
    }

    var isVisible: Bool { state == .showing || state == .shown }

    /// Builds the panel's backing store and lays out the SwiftUI content once, invisibly, at
    /// launch. Without this the first open takes ~130 ms (over the 100 ms budget); later opens ~15 ms.
    func prewarm() {
        guard state == .hidden, let screen = NSScreen.screens.first else { return }
        panel.setFrame(
            Self.drawerFrame(screenFrame: screen.frame, visibleFrame: screen.visibleFrame,
                             heightFraction: AppSettings.drawerHeight()),
            display: false
        )
        sheet.frame = Self.sheetFrame(in: panel.contentView!.bounds, visible: false)
        sheet.subviews.first?.frame = sheet.bounds
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        panel.orderOut(nil)
        panel.alphaValue = 1
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        switch state {
        case .shown, .showing:
            return
        case .hidden:
            guard Date().timeIntervalSince(lastAutoHide) > Self.reopenDebounce else { return }
            guard let screen = Self.targetScreen() else { return }
            let frame = Self.drawerFrame(
                screenFrame: screen.frame,
                visibleFrame: screen.visibleFrame,
                heightFraction: AppSettings.drawerHeight()
            )
            panel.setFrame(frame, display: false)
            sheet.frame = Self.sheetFrame(in: panel.contentView!.bounds, visible: false)
            sheet.subviews.first?.frame = sheet.bounds
        case .hiding:
            break // reverse the running animation from where it is
        }

        let started = ContinuousClock.now
        let interval = Self.signposter.beginInterval("Open")
        state = .showing
        onShow?()
        if StacheInstance.isReview {
            // Never key: a key panel takes the keystrokes the user types in other apps.
            panel.orderBack(nil)
        } else {
            panel.makeKeyAndOrderFront(nil)
        }
        panel.displayIfNeeded()
        Self.signposter.endInterval("Open", interval)
        let elapsed = started.duration(to: .now)
        Self.logger.debug("Drawer first frame after \(elapsed.components.attoseconds / 1_000_000_000_000_000) ms")
        installMonitors()
        animate(visible: true) { [weak self] in
            guard let self, self.state == .showing else { return }
            self.state = .shown
            self.panel.invalidateShadow()
        }
    }

    /// - Parameter automatic: true when closing because focus went elsewhere.
    func hide(automatic: Bool = false) {
        guard isVisible else { return }
        if automatic { lastAutoHide = Date() }
        state = .hiding
        removeMonitors()
        onHide?()
        animate(visible: false) { [weak self] in
            guard let self, self.state == .hiding else { return }
            self.panel.orderOut(nil)
            self.state = .hidden
        }
    }

    // MARK: - Animation

    private func animate(visible: Bool, completion: @escaping @MainActor () -> Void) {
        let bounds = panel.contentView!.bounds
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if reduceMotion {
            sheet.frame = Self.sheetFrame(in: bounds, visible: true)
            if visible && state == .showing && panel.alphaValue == 1 { panel.alphaValue = 0 }
        } else {
            panel.alphaValue = 1
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.animationDuration
            context.timingFunction = CAMediaTimingFunction(name: visible ? .easeOut : .easeIn)
            if reduceMotion {
                panel.animator().alphaValue = visible ? 1 : 0
            } else {
                sheet.animator().frame = Self.sheetFrame(in: bounds, visible: visible)
            }
        } completionHandler: {
            MainActor.assumeIsolated { completion() }
        }
    }

    // MARK: - Closing behaviours

    private func installMonitors() {
        guard keyMonitor == nil else { return }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Return only a Bool from the isolated block: NSEvent is not Sendable.
            let consumed = MainActor.assumeIsolated { () -> Bool in
                guard let self, event.window === self.panel else { return false }
                return self.handleDrawerKey(event)
            }
            return consumed ? nil : event
        }

        // The review copy ignores the user's clicks elsewhere (decision 047).
        guard !StacheInstance.isReview else { return }
        // Global monitors only see clicks delivered to other apps, i.e. outside the drawer.
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide(automatic: true) }
        }
    }

    /// The drawer's own keys (Esc closes; then `onKeyDown`). Returns whether the key was used.
    func handleDrawerKey(_ event: NSEvent) -> Bool {
        if event.keyCode == 53 /* Esc */ {
            if onEscape?() == true { return true }
            hide()
            return true
        }
        return onKeyDown?(event) ?? false
    }

    /// The panel, for the review copy's automation (decision 047).
    var window: NSPanel { panel }

    private func removeMonitors() {
        for monitor in [keyMonitor, clickOutsideMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(monitor)
        }
        keyMonitor = nil
        clickOutsideMonitor = nil
    }

    /// Whether a swipe up starting at `point` (screen coordinates) should close the drawer:
    /// the pointer is over the drawer and the content under it can't scroll further down
    /// (otherwise the swipe belongs to that content). Swipes up at the top edge are handled
    /// by `EdgeGestureMonitor` directly.
    func acceptsCloseSwipe(_ event: NSEvent, at point: CGPoint) -> Bool {
        guard isVisible, panel.frame.contains(point) else { return false }
        if event.window === panel, Self.canScrollFurtherDown(at: event) { return false }
        return true
    }

    /// Whether the scroll under the pointer still belongs to a scroll view, so a swipe there must
    /// not close the drawer. Looks at every scroll view from the innermost outwards (decision 048).
    private static func canScrollFurtherDown(at event: NSEvent) -> Bool {
        guard let contentView = event.window?.contentView,
              let hit = contentView.hitTest(contentView.convert(event.locationInWindow, from: nil))
        else { return false }
        var chain: [CloseSwipeRule.ScrollState] = []
        var scrollView = hit.enclosingScrollView
        while let current = scrollView {
            if let document = current.documentView {
                let visible = current.contentView.documentVisibleRect
                let docHeight = document.frame.height
                let overflows = docHeight > visible.height + 1
                let canScrollDown = overflows && (document.isFlipped ? visible.maxY < docHeight - 1 : visible.minY > 1)
                chain.append(.init(keepsItsScrolling: current is ContainedScrollView, overflows: overflows,
                                   canScrollDown: canScrollDown))
            }
            scrollView = current.enclosingScrollView
        }
        return CloseSwipeRule.blocks(chain)
    }

    // MARK: - Geometry

    /// The screen the drawer opens on, per the "Open on" setting.
    private static func targetScreen() -> NSScreen? {
        if StacheInstance.isReview, let screen = reviewScreen() { return screen }
        if AppSettings.screenMode() == .main { return NSScreen.screens.first }
        return screenUnderPointer()
    }

    /// The review copy opens on the screen whose name contains the `reviewScreen` setting, so a
    /// reviewer agent can check each display without moving the user's pointer (decision 047).
    private static func reviewScreen() -> NSScreen? {
        guard let name = UserDefaults.standard.string(forKey: "reviewScreen"), !name.isEmpty else { return nil }
        return NSScreen.screens.first { $0.localizedName.localizedCaseInsensitiveContains(name) }
    }

    private static func screenUnderPointer() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first {
            mouse.x >= $0.frame.minX && mouse.x <= $0.frame.maxX && mouse.y >= $0.frame.minY && mouse.y <= $0.frame.maxY
        } ?? NSScreen.main
    }

    /// Pure layout: the full width of the screen, hanging from just below the menu bar.
    nonisolated static func drawerFrame(
        screenFrame: NSRect,
        visibleFrame: NSRect,
        heightFraction: CGFloat = heightFraction
    ) -> NSRect {
        let height = (screenFrame.height * heightFraction).rounded()
        let top = visibleFrame.maxY
        return NSRect(x: screenFrame.minX, y: top - height, width: screenFrame.width, height: height)
    }

    /// Pure: the sheet fills the panel when visible and sits just above it when hidden.
    nonisolated static func sheetFrame(in bounds: NSRect, visible: Bool) -> NSRect {
        visible ? bounds : bounds.offsetBy(dx: 0, dy: bounds.height)
    }

    private static func bottomRoundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            let path = NSBezierPath()
            path.move(to: NSPoint(x: rect.minX, y: rect.maxY))
            path.line(to: NSPoint(x: rect.minX, y: rect.minY + radius))
            path.appendArc(withCenter: NSPoint(x: rect.minX + radius, y: rect.minY + radius),
                           radius: radius, startAngle: 180, endAngle: 270)
            path.line(to: NSPoint(x: rect.maxX - radius, y: rect.minY))
            path.appendArc(withCenter: NSPoint(x: rect.maxX - radius, y: rect.minY + radius),
                           radius: radius, startAngle: 270, endAngle: 360)
            path.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
            path.close()
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
