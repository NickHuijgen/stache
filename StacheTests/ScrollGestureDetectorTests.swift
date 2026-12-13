import Testing
@testable import Stache

struct ScrollGestureDetectorTests {
    private func detector() -> ScrollGestureDetector {
        ScrollGestureDetector(threshold: 30)
    }

    @Test func firesOnceThresholdIsReachedWithinWindow() {
        var d = detector()
        do { let fired = d.handle(amount: 0, phase: .began, time: 0); #expect(!fired) }
        do { let fired = d.handle(amount: 15, phase: .changed, time: 0.02); #expect(!fired) }
        do { let fired = d.handle(amount: 20, phase: .changed, time: 0.04); #expect(fired) }
    }

    @Test func slowScrollDoesNotFire() {
        var d = detector()
        _ = d.handle(amount: 0, phase: .began, time: 0)
        do { let fired = d.handle(amount: 20, phase: .changed, time: 0.01); #expect(!fired) }
        do { let fired = d.handle(amount: 20, phase: .changed, time: 0.30); #expect(!fired) } // window expired, run restarts
    }

    @Test func oppositeDirectionResetsTheRun() {
        var d = detector()
        _ = d.handle(amount: 0, phase: .began, time: 0)
        _ = d.handle(amount: 20, phase: .changed, time: 0.01)
        _ = d.handle(amount: -5, phase: .changed, time: 0.02)
        do { let fired = d.handle(amount: 20, phase: .changed, time: 0.03); #expect(!fired) }
    }

    @Test func zeroDeltaIsIgnored() {
        var d = detector()
        _ = d.handle(amount: 0, phase: .began, time: 0)
        _ = d.handle(amount: 20, phase: .changed, time: 0.01)
        _ = d.handle(amount: 0, phase: .changed, time: 0.02)
        do { let fired = d.handle(amount: 15, phase: .changed, time: 0.03); #expect(fired) }
    }

    @Test func momentumNeverFires() {
        var d = detector()
        do { let fired = d.handle(amount: 100, phase: .momentum, time: 0); #expect(!fired) }
    }

    @Test func oneSwipeOpensOnlyOnce() {
        var d = detector()
        _ = d.handle(amount: 0, phase: .began, time: 0)
        do { let fired = d.handle(amount: 40, phase: .changed, time: 0.01); #expect(fired) }
        do { let fired = d.handle(amount: 40, phase: .changed, time: 0.02); #expect(!fired) }
        do { let fired = d.handle(amount: 0, phase: .ended, time: 0.05); #expect(!fired) }
        do { let fired = d.handle(amount: 80, phase: .momentum, time: 0.06); #expect(!fired) }
        // A new gesture can fire again.
        _ = d.handle(amount: 0, phase: .began, time: 1)
        do { let fired = d.handle(amount: 40, phase: .changed, time: 1.01); #expect(fired) }
    }

    @Test func mouseWheelNeedsAPauseBeforeFiringAgain() {
        var d = detector()
        do { let fired = d.handle(amount: 40, phase: .none, time: 0); #expect(fired) }
        do { let fired = d.handle(amount: 40, phase: .none, time: 0.1); #expect(!fired) }
        do { let fired = d.handle(amount: 40, phase: .none, time: 0.6); #expect(fired) }
    }

    @Test func endedClearsPartialProgress() {
        var d = detector()
        _ = d.handle(amount: 0, phase: .began, time: 0)
        _ = d.handle(amount: 20, phase: .changed, time: 0.01)
        _ = d.handle(amount: 0, phase: .ended, time: 0.02)
        do { let fired = d.handle(amount: 20, phase: .none, time: 0.03); #expect(!fired) }
    }
}
