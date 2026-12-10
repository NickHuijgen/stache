# 013: An agent app can't rely on the SwiftUI Settings scene

**What happened.** M4 needed a Settings window reachable from the status item menu. The spec suggested the SwiftUI `Settings` scene.

**Why it doesn't work well.** An `LSUIElement` app has no menu bar, so ⌘, and the app menu's "Settings…" don't exist. Opening the scene from AppKit code is fragile. `NSApp.sendAction(Selector(("showSettingsWindow:")))` is blocked on current macOS, and SwiftUI's `openSettings` needs a SwiftUI view that is already on screen.

**What to do.** Host the SwiftUI settings view in your own `NSWindow` (`NSHostingController` with `sizingOptions = [.preferredContentSize]`), call `NSApp.activate()`, then `makeKeyAndOrderFront`. Keep an empty `Settings {}` scene only because `App` needs a scene.

**Also learned.** A function parameter with the same name as a static function hides it (`sensitivity(forThreshold: sensitivity)` → "cannot call value of non-function type"). Call it as `Self.sensitivity(...)`.
