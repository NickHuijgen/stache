# 031: Settings window layout: toolbar tabs, hand-built grouped sections

- **Status:** Accepted 2026-12-10 (M4). Refines 029.
- **Area:** Feature

## Context
The first M4 Settings window (a SwiftUI `TabView` around grouped `Form`s) looked wrong in manual testing:
- the segmented tab picker was squeezed under the title bar;
- the sliders showed tick marks;
- the labels were long;
- the window didn't fit its content, so the bottom of a tab was cut off.

## Decision
- **Tabs:** `NSTabViewController` with `tabStyle = .toolbar` and `window.toolbarStyle = .preference`, which gives the standard macOS preferences look: icon tabs in the toolbar, with the window title following the tab.
- **Window size:** `SettingsTabViewController` resizes the window to the selected pane on every tab switch, animated, keeping the top edge in place. It measures the pane with `NSHostingController.sizeThatFits(in:)`.
- **Sections:** small SwiftUI components (`SettingsPane`, `SettingsSection`, `SettingsRow`, `ValueSlider`) draw System Settings-style rounded groups with headers, dividers and footnotes. `Form(.grouped)` is not used, because it's a scroll view without a reliable intrinsic height.
- **Controls:** sliders snap in code (no tick marks) and show their value on the right. Small switch toggles. Shorter labels ("Show on: Screen with pointer / Main screen", sensitivity with tortoise/hare icons).

## Why
It matches what macOS users expect from a settings window, and each tab is exactly as tall as its content.

## Consequences
New settings use `SettingsSection` / `SettingsRow` rather than `Form`. Layout changes can be checked without screen-recording permission using the Debug-only `--snapshot-settings <dir>` launch argument (lesson 015).
