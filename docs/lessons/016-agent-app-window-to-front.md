# 016: Bringing an agent app's window to the front

**What happened.** The Settings window sometimes opened behind other apps.

**Why.** Since macOS 14, activation is *cooperative*. `NSApp.activate()` is a request that the frontmost app can decline, and `activate(ignoringOtherApps:)` is deprecated. The call also came from a status-item menu action, which runs while the menu is still tracking, a bad moment to activate.

**What to do.** Open windows from menu actions on the next run-loop turn (`DispatchQueue.main.async`). Then call `window.orderFrontRegardless()`, which raises the window even if activation is declined, then `makeKey()` and `NSApp.activate()`. Don't switch the activation policy to `.regular` just for this: that would show a Dock icon, which `LSUIElement` is meant to avoid.

**Status.** The fix is in, but whether it always works can only be confirmed by hand. If it still sometimes opens behind, the next step is `NSRunningApplication.current.activate(from: frontmostApp)`.
