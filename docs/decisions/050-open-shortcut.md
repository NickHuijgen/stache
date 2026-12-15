# 050: A global keyboard shortcut opens the drawer

- **Status:** Accepted 2026-12-15. Builds idea 2 of decision 045.
- **Area:** Feature

## Context
The drawer opened only with the top-edge swipe or the menu bar icon, and both need the pointer. A keyboard shortcut from any app was on the list of ideas (045).

## Decision
- **⌃⌥Space opens and closes the drawer from any app.** The user chose it: Spotlight uses ⌘Space, input sources ⌃Space, and Raycast and ChatGPT ⌥Space, but nothing common uses ⌃⌥Space.
- **Registered with Carbon's `RegisterEventHotKey`** (`OpenShortcut`). macOS delivers only that one combination to Stache, so there's no permission prompt (no Accessibility or Input Monitoring) and no work while idle. This is the API other Mac apps use for global shortcuts; it still works on macOS 27 (checked with a small test program, as above), and no dependency is needed.
- **It can be changed or turned off in Settings → General → Keyboard shortcut.** That section has three controls:
  - **The recorder:** click it, then press a combination. Esc cancels. While it records, the current shortcut is unregistered, so pressing it is recorded and doesn't toggle the drawer.
  - **×** turns the shortcut off.
  - **The arrow** puts ⌃⌥Space back.
- **Which combinations are allowed** (`Shortcut.check`, unit-tested):
  - a key needs ⌃, ⌥ or ⌘, because ⇧ alone would take a key from every app;
  - that includes F-keys: tested with posted key events on macOS 27, a bare F19 (and ⌃⌥F19) hot key never fired, while ⌃⌥⇧⌘J did;
  - Esc, Return, Tab and Delete without ⌃/⌥/⌘ are refused.
- **Storage:** a string in user defaults (`openShortcut`): `"<keyCode>:<modifier flags>"`. An empty string means off, and no value means the default.
- **The label is built from the current keyboard layout** (`UCKeyTranslate`), so on AZERTY a key shows the letter printed on it.
- **If registering fails,** Settings says so under the recorder.
- **The review copy never registers the shortcut,** just as it has no edge gesture (decision 047), so it can't take the user's shortcut. Its new `settings [TAB]` command renders a Settings tab off-screen, so reviewers can check Settings without activating the app.

## Why
- A recorder, rather than a fixed shortcut or a short list, because what's free differs per setup.

## Consequences
- A shortcut another app has taken might fail to register, or might go to whichever app registered it first. Only the error case can be shown.
- The shortcut works when Stache's drawer is closed and when it's open; it toggles.
