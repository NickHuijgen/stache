# 015: The drawer content slides inside a panel that stays still

- **Status:** Accepted 2026-12-10 (M1)
- **Area:** Architecture

## Context
SPEC §4.3: slide down from the top edge over ~180 ms, ease-out; fade instead when Reduce Motion is on. Moving the window itself would start it above the screen's top edge. With a monitor stacked above, the drawer would then briefly appear on that monitor.

## Decision
The `DrawerPanel` is transparent and positioned at its final frame before it is shown. Inside it, an `NSVisualEffectView` "sheet" (material `.popover`, bottom corners rounded with a stretchable `maskImage`, radius 14) is animated from just above the panel bounds to filling them (`NSAnimationContext`, 0.18 s, ease-out in / ease-in out). With Reduce Motion, the sheet stays put and the panel's `alphaValue` fades instead. The SwiftUI content keeps the same size throughout, so it never re-lays out during the animation.

## Why
The window's bounds clip the animation, so nothing ever draws on another screen. Only the sheet's origin moves (its size stays the same), which is cheap and helps the < 100 ms open budget.

## Consequences
For the 180 ms of the animation, the transparent part of the panel still catches clicks. The window shadow is recalculated (`invalidateShadow`) once the drawer has opened. A state machine (`hidden / showing / shown / hiding`) lets a show reverse a running hide.
