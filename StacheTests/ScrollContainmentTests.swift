import Foundation
import Testing
@testable import Stache

/// Scrolling in the clip editor stays in the editor (decision 048).
struct ScrollContainmentTests {
    @Test func scrollingPastTheBottomIsDropped() {
        #expect(ScrollContainment.swallows(deltaY: -10, offset: 500, maxOffset: 500))
        #expect(ScrollContainment.swallows(deltaY: -10, offset: 499.8, maxOffset: 500))
    }

    @Test func scrollingPastTheTopIsDropped() {
        #expect(ScrollContainment.swallows(deltaY: 10, offset: 0, maxOffset: 500))
    }

    @Test func scrollingWithinTheEditorGoesThrough() {
        #expect(!ScrollContainment.swallows(deltaY: -10, offset: 200, maxOffset: 500))
        #expect(!ScrollContainment.swallows(deltaY: 10, offset: 200, maxOffset: 500))
        // Back up from the bottom, back down from the top.
        #expect(!ScrollContainment.swallows(deltaY: 10, offset: 500, maxOffset: 500))
        #expect(!ScrollContainment.swallows(deltaY: -10, offset: 0, maxOffset: 500))
    }

    @Test func phaseEventsWithoutMovementGoThrough() {
        #expect(!ScrollContainment.swallows(deltaY: 0, offset: 500, maxOffset: 500))
    }

    @Test func aClipThatFitsLetsTheHistoryScroll() {
        #expect(!ScrollContainment.swallows(deltaY: -10, offset: 0, maxOffset: 0))
        #expect(!ScrollContainment.swallows(deltaY: 10, offset: 0, maxOffset: -20))
    }
}
