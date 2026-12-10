# 006: Test gestures from where the user actually is

**What happened.** Closing by swiping up worked only with the pointer inside the drawer. In manual testing, the user swiped down at the top edge to open and then, quite naturally, swiped straight back up without moving the pointer. Nothing happened.

**Why.** At the top edge the pointer is over the menu bar, so the scroll events go to another app. Only a **global** monitor sees them, and the close logic only had a **local** monitor checking `event.window === panel`.

**What to do.**
- When designing a gesture, list where the pointer will be at each step and which monitor (global or local) receives events there.
- Decide "where is the pointer" from `NSEvent.mouseLocation` (screen coordinates), not from `event.window`, which is `nil` for global events.
- Keep one scroll handler for related gestures (open and close) instead of separate monitors in different classes.
- Hand-test new interactions with the user before merging. Unit tests cover the detector, not the user's real movements.
