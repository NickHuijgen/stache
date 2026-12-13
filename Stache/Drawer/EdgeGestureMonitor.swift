import AppKit

/// Single source of scroll gestures for the drawer (Unclutter style):
/// - drawer hidden: pointer at the very top of a screen + swipe/scroll **down** opens it;
/// - drawer visible: swipe/scroll **up** closes it, either at the top edge or inside the drawer
///   (unless the content under the pointer can still scroll in that direction).
///
/// Uses a global monitor (events going to other apps, e.g. the menu bar) and a local monitor
/// (events going to Stache's own windows). Neither needs Accessibility permission.
@MainActor
final class EdgeGestureMonitor {
    /// Distance from the top edge (pt) that still counts as "at the top".
    nonisolated static let edgeTolerance: CGFloat = 2

    private let drawer: DrawerController
    private var openDetector = ScrollGestureDetector(threshold: AppSettings.defaultGestureThreshold)
    private var closeDetector = ScrollGestureDetector(threshold: AppSettings.defaultGestureThreshold)
    /// Settings are cached and refreshed on change, so the per-scroll-event path stays cheap.
    private var screenMode = AppSettings.ScreenMode.pointer
    private var defaultsObserver: NSObjectProtocol?
    /// Decided when a gesture starts: may this gesture close the drawer?
    private var closeEligible = false
    private var globalMonitor: Any?
    private var localMonitor: Any?

    init(drawer: DrawerController) {
        self.drawer = drawer
    }

    func start() {
        guard globalMonitor == nil else { return }
        applySettings()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.applySettings() }
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return event
        }
    }

    func stop() {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
        defaultsObserver = nil
    }

    private func applySettings() {
        let threshold = AppSettings.gestureThreshold()
        openDetector.threshold = threshold
        closeDetector.threshold = threshold
        screenMode = AppSettings.screenMode()
    }

    /// Screens where the top-edge gesture works, per the "Open on" setting.
    private var gestureScreenFrames: [CGRect] {
        let screens = screenMode == .main ? Array(NSScreen.screens.prefix(1)) : NSScreen.screens
        return screens.map(\.frame)
    }

    private func handle(_ event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let atTop = Self.isAtTopEdge(mouse, screenFrames: gestureScreenFrames)
        let phase = event.gesturePhase

        if drawer.isVisible {
            openDetector.reset()
            if phase == .began || phase == .none {
                closeEligible = atTop || drawer.acceptsCloseSwipe(event, at: mouse)
            }
            guard closeEligible else { return }
            if closeDetector.handle(amount: -event.physicalDownwardDelta, phase: phase, time: event.timestamp) {
                drawer.hide()
            }
        } else {
            closeDetector.reset()
            closeEligible = false
            guard atTop else {
                openDetector.reset()
                return
            }
            if openDetector.handle(amount: event.physicalDownwardDelta, phase: phase, time: event.timestamp) {
                drawer.show()
            }
        }
    }

    /// Pure: is the point within `edgeTolerance` of the top of the screen that contains it?
    /// Bounds are inclusive because the pointer can sit exactly on `maxY`.
    nonisolated static func isAtTopEdge(_ point: CGPoint, screenFrames: [CGRect]) -> Bool {
        guard let frame = screenFrames.first(where: {
            point.x >= $0.minX && point.x <= $0.maxX && point.y >= $0.minY && point.y <= $0.maxY
        }) else { return false }
        return frame.maxY - point.y <= edgeTolerance
    }
}
