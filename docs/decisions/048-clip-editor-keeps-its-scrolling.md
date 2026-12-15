# 048: Scrolling in the clip editor stays in the editor

- **Status:** Accepted 2026-12-15. Adds to 032 (current clip and editing).
- **Area:** Feature

## Context
The clip editor (decision 032) is a scrolling text view inside the scrolling clipboard history. When the user scrolled to the end of a long clip and kept scrolling, AppKit passed the rest of the swipe, momentum included, on to the history. The history scrolled and the editor slid out of view.

## Decision
- **The editor's scroll view (`ContainedScrollView`) drops scroll events that would push past its top or bottom.** It never passes them on, so the history stays put. Events within range, and the phase events of a gesture (no movement), go through as usual.
- **When the clip fits and the editor has nothing to scroll,** events pass through, so scrolling over a short clip's editor scrolls the history as before.
- **A swipe up over the editor doesn't close the drawer while the editor has something to scroll,** even at its end. The swipe-up close gesture (decision 017) used to check only the scroll view under the pointer, so at the editor's end a fresh swipe closed the drawer, and the editor with it. It now looks at every scroll view under the pointer, from the innermost outwards:
  - one that can still scroll down blocks the close;
  - an editor with more content than fits also blocks it, because it drops the swipe rather than passing it on;
  - anything else passes the decision to the scroll view around it.

  Over a short clip, the history decides, as before.
- Both rules are pure functions (`ScrollContainment.swallows`, `CloseSwipeRule.blocks`) with unit tests.

## Why
- Once a long clip is open for editing, the pointer is over the editor. Scrolling there should only ever move the editor; that's what text areas inside scrolling pages usually do.
- Passing events through when there's nothing to scroll avoids a dead zone in the list.

## Consequences
- The editor doesn't rubber-band at its ends, because those events are dropped before AppKit can bounce.
- To scroll the history or close the drawer with a swipe while editing a long clip, the pointer goes outside the editor. Esc and clicking outside still close it.
