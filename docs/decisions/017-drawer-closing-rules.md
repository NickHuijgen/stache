# 017: Drawer closing rules

- **Status:** Accepted 2026-12-10 (M1)
- **Area:** Feature

## Context
SPEC §4.3: close on Esc, click outside, swipe up inside the drawer "while the scratchpad is not scrolling", clicking the menu bar icon again, and after pasting a clip.

## Decision
While the drawer is visible (monitors are installed only then):
- **Esc:** local `keyDown` monitor, keyCode 53, only for events in the panel; the event is consumed.
- **Click outside:** the panel resigning key (`resignKey` override) and a global `left/rightMouseDown` monitor, which only sees clicks in other apps.
- **Menu bar icon:** toggles. Because a click elsewhere may first resign key, a show within **0.3 s** of an automatic hide is ignored, so the drawer doesn't immediately reopen.
- **Swipe up at the top edge:** the same place and motion as opening, reversed. This was added after manual testing: the natural move after opening is to swipe straight back up without moving the pointer. Those events go to the menu bar or another app, so only the global monitor sees them.
- **Swipe up inside the drawer:** "inside" means the pointer's screen position is within the panel frame, not which window received the event (more robust). How we read "while not scrolling": when a gesture starts, find the scroll view under the pointer. If it can still scroll further down (fingers up = see more content), the swipe belongs to that content and does not close the drawer. Otherwise it closes.
- Both swipe-up cases go through `EdgeGestureMonitor`, the single scroll handler (global + local monitor), with the same detector as opening (30 pt within 150 ms).
- **After pasting:** comes with copy-back in M2.

## Why
One scroll handler for open and close means one place to tune and no fighting between monitors. Using the scroll view under the pointer makes the rule general, so it will also work for the clipboard list and the scratchpad without special cases.

## Consequences
Deciding once, when the gesture starts, means scrolling to the bottom and continuing the same swipe won't close the drawer; you have to swipe again. That is intentional.
