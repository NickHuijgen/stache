# 006: Drawer is a non-activating NSPanel at status-bar level

- **Status:** Accepted (spec §4.1), built in M0
- **Area:** Architecture

## Context
The drawer must appear over everything, on every Space and over full-screen apps, take typing for the scratchpad, and not steal app activation.

## Decision
`DrawerPanel: NSPanel` with `[.nonactivatingPanel, .borderless]`, `level = .statusBar`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]`, `canBecomeKey = true`. The panel is created once and hidden, never destroyed.

## Why
A non-activating panel can become key (so you can type in it) without bringing Stache to the front, so the app you were in stays the frontmost app (which matters for the clipboard exclusion list too).

## Consequences
SwiftUI content is hosted in an `NSHostingView`. Keeping one panel preserves state between openings (SPEC §4.3).
