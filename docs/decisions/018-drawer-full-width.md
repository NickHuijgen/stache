# 018: Drawer spans the full screen width

- **Status:** Accepted 2026-12-10 (M1). Supersedes the width part of 007.
- **Area:** Feature

## Context
007 followed SPEC §4.1's "max width of ~1100 pt, centred". On a large display, manual testing showed that looks too small: the drawer only covered a small part of the screen.

## Decision
The drawer is always the full width of the screen under the pointer: `x = screen.minX`, `width = screen.width`. Height (40%) and position (directly below the menu bar) are unchanged from 007.

## Why
The user's preference after trying it. Full width also matches the Unclutter feel of the whole top edge pulling down.

## Consequences
The rounded bottom corners now sit at the screen edges. A max-width or width-percentage setting could come back in M4 if wanted. On ultra-wide screens the 40/60 split gives the clipboard list a lot of room; revisit in M2 if rows look sparse.
