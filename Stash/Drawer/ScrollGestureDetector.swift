import Foundation

/// Pure state machine that decides when a run of scroll events counts as a swipe.
///
/// Callers convert each `NSEvent` into an `amount` that is positive in the wanted
/// direction (already corrected for natural scrolling), plus a phase and a timestamp.
/// The detector fires once when the accumulated amount within `window` seconds
/// reaches `threshold`, then ignores everything (including momentum) until a new
/// gesture starts.
struct ScrollGestureDetector: Sendable {
    enum Phase: Sendable, Equatable {
        /// Trackpad gesture started (`.began` / `.mayBegin`).
        case began
        case changed
        /// Trackpad gesture ended or was cancelled.
        case ended
        /// Inertial scrolling after the fingers left the trackpad.
        case momentum
        /// Device without phases (classic mouse wheel).
        case none
    }

    var threshold: Double
    var window: TimeInterval = 0.15
    /// For phase-less devices: a pause this long counts as a new gesture.
    var quietGap: TimeInterval = 0.3

    private var accumulated: Double = 0
    private var windowStart: TimeInterval?
    private var suppressed = false
    private var lastTime: TimeInterval = -.infinity

    init(threshold: Double) {
        self.threshold = threshold
    }

    /// Clears the current run. Does not lift post-trigger suppression.
    mutating func reset() {
        accumulated = 0
        windowStart = nil
    }

    /// Returns `true` exactly once per qualifying swipe.
    mutating func handle(amount: Double, phase: Phase, time: TimeInterval) -> Bool {
        defer { lastTime = time }

        if suppressed {
            let newGesture = phase == .began || (phase == .none && time - lastTime > quietGap)
            guard newGesture else { return false }
            suppressed = false
        }

        switch phase {
        case .momentum:
            return false
        case .ended:
            reset()
            return false
        case .began:
            reset()
        case .changed, .none:
            break
        }

        if let start = windowStart, time - start > window {
            reset()
        }
        if amount == 0 { return false }
        guard amount > 0 else {
            reset()
            return false
        }

        if windowStart == nil { windowStart = time }
        accumulated += amount
        guard accumulated >= threshold else { return false }

        reset()
        suppressed = true
        return true
    }
}
