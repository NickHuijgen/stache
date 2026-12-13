import AppKit
import Testing
@testable import Stache

struct EdgeGeometryTests {
    let main = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let external = CGRect(x: 1512, y: -200, width: 2560, height: 1440)

    @Test func topOfMainScreenCounts() {
        #expect(EdgeGestureMonitor.isAtTopEdge(CGPoint(x: 700, y: 982), screenFrames: [main, external]))
        #expect(EdgeGestureMonitor.isAtTopEdge(CGPoint(x: 700, y: 980.5), screenFrames: [main, external]))
    }

    @Test func belowTheEdgeDoesNotCount() {
        #expect(!EdgeGestureMonitor.isAtTopEdge(CGPoint(x: 700, y: 970), screenFrames: [main, external]))
    }

    @Test func usesTheTopOfTheScreenThePointerIsOn() {
        // Same height as main's top, but on the taller external screen: not its top edge.
        #expect(!EdgeGestureMonitor.isAtTopEdge(CGPoint(x: 2000, y: 982), screenFrames: [main, external]))
        #expect(EdgeGestureMonitor.isAtTopEdge(CGPoint(x: 2000, y: 1240), screenFrames: [main, external]))
    }

    @Test func sheetSitsAbovePanelWhenHidden() {
        let bounds = NSRect(x: 0, y: 0, width: 1100, height: 400)
        #expect(DrawerController.sheetFrame(in: bounds, visible: true) == bounds)
        #expect(DrawerController.sheetFrame(in: bounds, visible: false).minY == 400)
    }
}
