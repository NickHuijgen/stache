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

    // MARK: - Closing the drawer with a swipe up (CloseSwipeRule)

    private typealias State = CloseSwipeRule.ScrollState
    private let editorAtEnd = State(keepsItsScrolling: true, overflows: true, canScrollDown: false)
    private let shortClipEditor = State(keepsItsScrolling: true, overflows: false, canScrollDown: false)
    private let historyScrollable = State(keepsItsScrolling: false, overflows: true, canScrollDown: true)
    private let historyAtEnd = State(keepsItsScrolling: false, overflows: true, canScrollDown: false)

    @Test func aSwipeAtTheEndOfALongClipInTheEditorDoesntCloseTheDrawer() {
        #expect(CloseSwipeRule.blocks([editorAtEnd, historyAtEnd]))
    }

    @Test func overAShortClipTheHistoryDecides() {
        #expect(CloseSwipeRule.blocks([shortClipEditor, historyScrollable]))
        #expect(!CloseSwipeRule.blocks([shortClipEditor, historyAtEnd]))
    }

    @Test func anOrdinaryScrollViewAtItsEndAllowsTheClose() {
        #expect(!CloseSwipeRule.blocks([historyAtEnd]))
        #expect(CloseSwipeRule.blocks([historyScrollable]))
        #expect(!CloseSwipeRule.blocks([]))
    }
}
