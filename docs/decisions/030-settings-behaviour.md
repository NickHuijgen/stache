# 030: What each setting does

- **Status:** Accepted 2026-12-10 (M4)
- **Area:** Feature

## Context
SPEC §8 lists the settings but not their exact behaviour.

## Decision
| Setting | Default | Range / options | Behaviour |
|---|---|---|---|
| Launch at login | off | — | `SMAppService.mainApp`. If macOS needs approval, Settings shows "Open Login Items…". Also in the right-click menu. |
| Drawer opacity | 35% | 0–80%, 5% steps | Tint of the window background colour over the frosted material; applies live (decision 043). |
| Drawer height | 40% | 25–70% of the screen, 5% steps | Applies the next time the drawer opens. |
| Open on | All screens (pointer) | All screens / Main screen only | "Main" = `NSScreen.screens.first` (the menu-bar screen in Displays settings). It limits both where the drawer opens and where the top-edge gesture works. |
| Gesture sensitivity | threshold 30 pt | 12–80 pt | The UI shows *sensitivity* (Low → High), stored as the threshold mirrored within its range. Applies to both the open and the close swipe. |
| Pause capturing | off | — | Also in the right-click menu. While paused, `changeCount` is still tracked but contents are never read, so copies made during the pause are **not** imported on resume. The menu bar icon switches to a filled, dimmed tray; the clip list shows a "Capturing paused" bar with Resume. |
| Excluded apps | 1Password 7/8, Bitwarden, Keychain Access, Passwords | add via app picker, remove, restore defaults | Rows show app icon and name; "Not installed" if the bundle ID isn't found. |
| Clear history | — | button with confirmation | Removes all **unpinned** clips. Pins are kept, because pinning is deliberate. |
| Clear history on quit | off | — | Same rule as the button: pins survive. |
| Scratchpad font size | 14 pt | 11–24 pt | Headings and code scale with it. |

"Show/hide markdown syntax characters" stays a later item, as the spec says.

## Why
These follow common macOS conventions. The pause and clear rules protect what the user meant: what was copied during a pause stays private, and pinned clips stay pinned.

## Consequences
To remove a pinned clip, unpin it or delete it individually.
