import AppKit
import Testing
@testable import Stache

struct DrawerLayoutTests {
    @Test func spansTheFullScreenWidth() {
        let screen = NSRect(x: 0, y: 0, width: 3008, height: 1692)
        let visible = NSRect(x: 0, y: 0, width: 3008, height: 1662)
        let frame = DrawerController.drawerFrame(screenFrame: screen, visibleFrame: visible)
        #expect(frame.minX == screen.minX)
        #expect(frame.width == screen.width)
        #expect(frame.height == (1692 * 0.4).rounded())
        #expect(frame.maxY == visible.maxY)
    }

    @Test func followsScreensWithNegativeOrigin() {
        let screen = NSRect(x: -1024, y: 200, width: 1024, height: 768)
        let frame = DrawerController.drawerFrame(screenFrame: screen, visibleFrame: screen)
        #expect(frame.minX == -1024)
        #expect(frame.width == 1024)
        #expect(frame.maxY == screen.maxY)
    }
}
