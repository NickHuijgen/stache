# 020: Checking the drawer UI from the terminal

## What happened
Building the notes sidebar, every unit test passed, but the installed app showed an empty editor. The text view connected the note's `textSource` before loading its text, so `currentText` read the still-empty view. The fake editor in the tests did those two steps in the other order, so the tests couldn't catch it. Only a look at the real drawer showed it.

## What to do
- For the README screenshot, use `make screenshot` (decision 040). It handles demo data, the backdrop, the screen choice and the crop.
- `open -a Stache --args --open-drawer` opens the drawer at launch. `screencapture -x out.png` then captures the whole screen. Full-screen capture works from the terminal, but `screencapture -l <window>` doesn't (lesson 015). Crop with `sips -c <h> <w> --cropOffset <y> <x>`.
- Set up states with files and defaults before launching, for example extra `.md` files in `Notes/`, or `defaults write app.stache.Stache notesSidebarCollapsed -bool true`.
- `osascript` can't send keystrokes ("not allowed to send keystrokes"), because the terminal doesn't have Accessibility permission. Clicks and typing still need a manual check.
- Back up real user data before the first launch of a build that migrates it, and remove any test files you seeded in the real folders afterwards.
- When a fake stands in for an AppKit view, keep the order of its steps the same as the real one, or check the real view once.

## Later in the same feature
- **SwiftUI `List` in the drawer panel misbehaved.** Rows didn't redraw after changes: the sidebar showed one stale row while the library held four notes. `contextMenu(forSelectionType:primaryAction:)` never fired on double-click, and a drop above the first row moved the note to the bottom. A hand-built `ScrollView` + `LazyVStack`, with our own tap, double-tap and drop handling, behaves predictably.
- **A quit during launch saved an empty state.** `make install` relaunches the app. Quitting it straight away ran `applicationWillTerminate` before the async `load()` had finished, and that wrote an index with no notes. Anything saved on quit must check that it has finished loading first (`NotesLibrary.isLoaded`).
- **Quit gracefully before reinstalling:** `osascript -e 'tell application "Stache" to quit'` runs `applicationWillTerminate`, which saves. `pkill` doesn't, so unsaved text is lost. `make install` now quits gracefully first and uses `pkill` only as a fallback. Wrap the call in `if application "Stache" is running`, because otherwise `tell` launches it.
