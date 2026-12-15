# 025: Letting an agent see and use Stache

## What happened
Building the review loop (decision 047), computer use was the obvious way to let a reviewer agent click around in Stache. It ran into four problems:
- `request_access` said "Stache" and `app.stache.Stache` don't match any installed or running app. Computer use doesn't list menu-bar-only apps (`LSUIElement`). After a switch to a regular app it did find it.
- Computer use asks the user to allow each app in every session, and that can't be turned off.
- With the drawer opened by another process, keystrokes the user typed in another app landed in the drawer's search field. The drawer is a non-activating panel that becomes key, so it receives keys without the app being active.
- `--open-drawer` at launch closed straight away when the launch didn't make Stache frontmost, because losing key status closes the drawer.

## What to do
- Test with the review copy (`scripts/review/review-app.sh`), not the installed Stache. It drives itself from inside the app, so it needs no computer use and no permissions.
- Any window shown for automated testing must not become key (`canBecomeKey` false), or it takes the user's keyboard.
- `NSView.cacheDisplay(in:to:)` renders a window's views to an image without Screen Recording permission. Behind-window materials render as a plain fill.
- For an element list, walk `accessibilityChildren()`, and fall back to `subviews` for plain container views, which hide their children from accessibility.
- Synthesized clicks: queue them with `NSApp.postEvent`. A mouse-down passed to `NSWindow.sendEvent` hangs in `NSTextView`'s tracking loop, which waits for a mouse-up that hasn't been sent yet.
- SwiftUI `.onKeyPress` doesn't see keys sent to a window that isn't key.
- Synthesized scrolling: an `NSEvent` made from a scroll `CGEvent` belongs to no window. Its `locationInWindow` is then the screen point, which the window reads as its own coordinates, and queuing it with `postEvent` delivers it nowhere in an inactive app. Set the CG location to the window point and pass each event to `window.sendEvent`. Send a whole gesture (scroll phases began, changed, ended, then momentum), because how AppKit hands a scroll to the scroll view around it depends on the phases. A plain wheel event didn't reproduce decision 048's bug.
- AppleScript `quit` on an app that hangs blocks for 2 minutes: wrap it in `with timeout of 3 seconds`.
- Keys sent with `NSWindow.sendEvent` skip `NSEvent` local monitors. Call the drawer's key handling (`handleDrawerKey`) first.
- Two copies of the app share the executable name `Stache`: never quit or check for it with `pkill -x` or `application "Stache"`.
