# 007: Drawer geometry: below the menu bar, capped width, 40% height

- **Status:** Accepted, built in M0
- **Area:** Feature

## Context
SPEC §4.1: on the screen with the pointer, full width or max ~1100 pt centred, ~40% height.

## Decision
Frame = width `min(screen.width, 1100)`, centred on the screen; height `round(screen.height × 0.4)`; top edge at `visibleFrame.maxY`, i.e. hanging directly below the menu bar. Computed by the pure function `DrawerController.drawerFrame(...)`.

## Why
Hanging below the menu bar keeps the menu bar visible and usable. A pure function can be unit-tested without real screens.

## Consequences
M1 will slide it in from this frame. Making the drawer height and maximum width configurable comes in M4 Settings.
