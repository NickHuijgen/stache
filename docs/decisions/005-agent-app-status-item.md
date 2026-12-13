# 005: Menu bar agent app with a status item

- **Status:** Accepted (spec §3), built in M0
- **Area:** Feature

## Context
Stache is a utility that should never clutter the Dock.

## Decision
`LSUIElement = YES`. `NSStatusItem` with SF Symbol `tray.and.arrow.down`: left click toggles the drawer; right click or ⌃-click shows a menu (M0: Quit; later Settings, Launch at login, Pause).

## Why
This is the usual pattern for menu bar utilities. ⌃-click is included because macOS users expect it to act as a right click.

## Consequences
The menu is shown with `NSMenu.popUp(positioning:at:in:)` rather than assigning `statusItem.menu`, because assigning it would take over left clicks.
