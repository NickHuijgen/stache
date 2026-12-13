# 029: Settings window owned by AppKit; settings in UserDefaults with clamped accessors

- **Status:** Accepted 2026-12-10 (M4)
- **Area:** Architecture

## Context
SPEC §3/§8 asks for a SwiftUI `Settings` scene and `@AppStorage`. Stache is an agent app (`LSUIElement`) with no menu bar, so ⌘, never reaches it, and opening the SwiftUI Settings scene from AppKit code is unreliable (the old `showSettingsWindow:` selector is blocked; `openSettings` needs a SwiftUI view that is already on screen).

## Decision
- `SettingsView` (SwiftUI, tabs General / Clipboard / Scratchpad) lives in a normal `NSWindow` owned by `SettingsWindowController`. It opens from the status item menu ("Settings…"), closes the drawer first and activates Stache. The `Settings` scene stays only because an `App` needs one, with an empty body.
- Views bind with `@AppStorage` (as the spec says). Non-view code reads through `AppSettings`: one place for keys, defaults and ranges, with stored values clamped to their range.
- Code on hot paths caches settings and refreshes them on `UserDefaults.didChangeNotification`. These are the edge gesture (every scroll event) and the scratchpad fonts (every keystroke). The 0.5 s pasteboard tick and the drawer opening read defaults directly.

## Why
This window reliably appears in front, even from an agent app. Keeping all keys and limits in one place means a bad stored value can never produce a 5% or 500% drawer.

## Consequences
Settings take effect immediately without restarting. A font size change restyles the whole scratchpad once.
