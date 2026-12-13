# 015: Settings window sizing, and checking UI without Screen Recording

**What happened.** The first Settings window looked cramped and cut off. Three attempts to fix it taught three things:
1. A grouped `Form` with `.fixedSize(vertical: true)` lost its grouped styling and still didn't report its real height.
2. `NSTabViewController` (toolbar style) does **not** resize the window when you switch tabs.
3. When resizing by hand, `pane.view.fittingSize` reflected the tab container, so the window grew but never shrank.

**What to do.**
- Build grouped sections from stacks (see `SettingsSection`) so the content has a real intrinsic size.
- Resize the window yourself in `tabView(_:didSelect:)` and measure with `NSHostingController.sizeThatFits(in:)`, which asks SwiftUI for the ideal size (hosting controllers typed as `NSHostingController<AnyView>` so the cast works).

**Checking the result without Screen Recording permission.** `screencapture -l <windowID>` fails ("could not create image from window") because the terminal lacks Screen Recording. Instead, a Debug build accepts `--snapshot-settings <dir>`. It opens Settings, cycles the tabs, and writes `settings-<tab>.png` using `cacheDisplay(in:to:)` on the window's frame view (title bar and toolbar included):
```
xcodebuild -scheme Stache -configuration Debug -derivedDataPath build build
build/Build/Products/Debug/Stache.app/Contents/MacOS/Stache --snapshot-settings /tmp/shots &
```
Stop it by PID (`kill $!`). **Don't** use `pkill -f "Debug/Stache.app"`: `-f` also matches the shell running that command line, which then kills itself (exit 137).

## State that doesn't live in UserDefaults

**What happened.** After toggling *Launch at Login* from the menu bar icon, the Settings switch still showed the old value. *Pause capturing* stayed in sync.

**Why.** Pause is a `UserDefaults` key: the menu writes it and the Settings toggle is bound with `@AppStorage`, which updates on change. The login item's state lives in macOS (`SMAppService.mainApp.status`), and the Settings view had copied it into `@State` once, when it appeared. The window is reused, so it never re-read it.

**What to do.** For state owned by the system, keep one shared `@Observable` model (`LaunchAtLogin.shared`) that every UI reads. Refresh it after each change, when the menu opens, and when the window becomes key, which also catches changes made in System Settings. Never copy it into view `@State`.
