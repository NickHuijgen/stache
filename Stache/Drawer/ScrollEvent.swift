import AppKit

extension NSEvent {
    /// Scroll phase in the detector's terms.
    var gesturePhase: ScrollGestureDetector.Phase {
        if !momentumPhase.isEmpty { return .momentum }
        if phase.contains(.began) || phase.contains(.mayBegin) { return .began }
        if phase.contains(.ended) || phase.contains(.cancelled) { return .ended }
        if phase.isEmpty { return .none }
        return .changed
    }

    /// Vertical movement of the fingers / wheel, positive = physically downward,
    /// independent of the "natural scrolling" setting.
    var physicalDownwardDelta: Double {
        let dy = Double(scrollingDeltaY)
        return isDirectionInvertedFromDevice ? dy : -dy
    }
}
