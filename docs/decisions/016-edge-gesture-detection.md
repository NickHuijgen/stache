# 016: Top-edge gesture detection rules

- **Status:** Accepted 2026-12-10 (M1)
- **Area:** Feature

## Context
SPEC §4.2: pointer at the very top of a screen + scroll/swipe down opens the drawer; respect natural scrolling; one swipe opens once; must not interfere with the menu bar.

## Decision
- A global and a local `.scrollWheel` monitor feed `EdgeGestureMonitor`. Neither needs Accessibility permission. The same monitor also handles swipe-up-to-close (see 017): it opens while the drawer is hidden and closes while it is visible.
- "At the top" = within **2 pt** of the top of the screen containing the pointer (bounds inclusive, since the pointer can sit exactly on `maxY`). Moving away from the edge resets progress.
- Direction is physical: `isDirectionInvertedFromDevice ? scrollingDeltaY : -scrollingDeltaY`, positive = fingers or wheel moving down, whatever the natural-scrolling setting.
- A pure `ScrollGestureDetector` fires when **≥ 30 pt** accumulates within **150 ms**. Movement in the opposite direction resets it; zero-delta events are ignored; momentum never fires. After firing, it ignores everything until a new gesture (`.began`) or, for phase-less mouse wheels, a 0.3 s pause.
- The threshold is a constant for now; it becomes the "gesture sensitivity" setting in M4.

## Why
This copies Unclutter's feel while keeping the logic pure and unit-tested (`ScrollGestureDetectorTests`, `EdgeGeometryTests`). Our monitors only observe scroll events and never consume or block them, so the menu bar keeps working.

## Consequences
Stache gets a callback for every scroll event system-wide. The handler is a few comparisons, but this is the one always-on cost besides pasteboard polling (keep it cheap). The full-screen auto-hiding menu bar still has to be verified by hand.
