import AppKit
import Testing
@testable import Stash

struct DrawerLayoutTests {
    @Test func wideScreenIsCappedAndCentred() {
        let screen = NSRect(x: 0, y: 0, width: 2000, height: 1000)
        let visible = NSRect(x: 0, y: 0, width: 2000, height: 970)
        let frame = DrawerController.drawerFrame(screenFrame: screen, visibleFrame: visible)
        #expect(frame.width == 1100)
        #expect(frame.midX == screen.midX)
        #expect(frame.height == 400)
        #expect(frame.maxY == visible.maxY)
    }

    @Test func narrowScreenUsesFullWidth() {
        let screen = NSRect(x: -1024, y: 0, width: 1024, height: 768)
        let frame = DrawerController.drawerFrame(screenFrame: screen, visibleFrame: screen)
        #expect(frame.width == 1024)
        #expect(frame.minX == -1024)
    }
}
