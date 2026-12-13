# 032: Current clip on top, click to edit, live updates

- **Status:** Accepted 2026-12-10. Changes SPEC §5.4 (click behaviour) and refines 021.
- **Area:** Feature

## Context
The user wants to edit clipboard history. The clip that is on the clipboard right now should always be at the top, and clicking a clip should turn it into an editor, like the scratchpad, for the current clipboard value. Rows were also too small.

## Decision
- **Current clip:** `ClipStore.currentID` is the clip that's on the system clipboard now.
  - It is set when the monitor captures a copy or Stache writes a clip.
  - It is cleared when the clipboard changes to something Stache doesn't store: a password, an excluded app, while paused, or non-text content.
  - It's shown in its own "Current clipboard" section above Pinned and Recent, even while searching. Trimming never removes it.
  - It survives a relaunch only if `pasteboard.changeCount` is unchanged, which proves the clipboard wasn't touched, without reading it.
- **Click (user's choice):** a click copies the clip, makes it current and opens it in the editor. The drawer stays open. Clicking the current row opens the editor too. ⌥-click copies without formatting first.
- **Return / ⌘1–9** keep the old fast path: copy and close the drawer.
- **Live edits (user's choice):** `ClipEditSession` writes after a 0.3 s typing pause. It also writes pending changes immediately on Done, on switching clips, and when the drawer closes. Each write puts the text on the clipboard (plain, with the internal marker) and updates the history entry, so ⌘V always pastes what the editor shows.
- **Formatting (user's choice):** editing works on plain text. Once edited, the clip's RTF is dropped, and the editor says so.
- **Empty text** is never written. Clearing the editor doesn't empty the clipboard or the entry.
- **Duplicates:** if an edit makes a clip identical to another, the other is merged in and its pin is kept.
- **Something copied elsewhere while editing:** the current clip changes, so editing ends.
- **Rows:** body-size text, up to 3 lines, more padding (minimum 44 pt), 18 pt app icons.
- **Editor:** an `NSTextView` that handles ⌘Z/X/C/V/A itself, sharing `performStandardEditingShortcut` with the scratchpad.

## Why
Live writing matches "edit the current clipboard value": there's no Save step to forget. Keeping Return and ⌘1–9 as copy-and-close keeps the fast paste flow for keyboard users.

## Consequences
A click no longer closes the drawer. Close it with Esc, a click outside or a swipe, then ⌘V. The edited text gets a new timestamp.
