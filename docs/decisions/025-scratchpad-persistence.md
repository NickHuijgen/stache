# 025: Scratchpad persistence: who owns the text, when it saves, who wins a conflict

- **Status:** Accepted 2026-12-10 (M3). File location superseded by [036](036-notes-sidebar.md): each note is its own file in `Notes/`; the rules below apply per note.
- **Area:** Architecture

## Context
SPEC §6.1: plain markdown file `~/Library/Application Support/Stache/scratchpad.md` is the source of truth; autosave ~1 s after typing stops, plus on drawer close and app quit; reload when the file changes on disk. CLAUDE.md: no per-keystroke full-document work; file I/O off the main actor.

## Decision
- **Live text lives in the text view.** `ScratchpadDocument` (`@Observable`, `@MainActor`) gets a cheap `noteEdited()` per keystroke (sets dirty, restarts a 1 s debounce `Task`) and only pulls the full string from the view when it saves. Binding the whole string through SwiftUI would copy 5,000 lines per keystroke.
- **Saving:** atomic write through the `ScratchpadFile` actor (off the main actor), creating the folder if needed. The drawer's new `onHide` hook triggers a save on close. On quit, `applicationWillTerminate` does one **blocking** write, because an async save would not finish before the process exits. This is the only main-thread file write.
- **Watching:** `FileWatcher` watches the folder (atomic saves by other editors replace the file) and the file itself (in-place writes), re-arming the file watch after each folder change.
- **Deciding on a disk change:** contents equal to what we last wrote, or to what is on screen, are ignored, so our own writes never trigger a reload. With **unsaved local edits, local wins**: the next save overwrites the file. Otherwise the new contents replace the text (selection kept where possible; undo history for the old text is cleared). A deleted file is ignored and recreated on the next save.

## Why
This keeps per-keystroke cost constant and avoids reload loops. It never loses what you are typing. "Local wins" is the simplest rule that can't throw away unsaved typing; a merge UI would be overkill for a personal scratchpad.

## Consequences
An edit made elsewhere while you have unsaved Stache edits (a window of at most ~1 s) is overwritten. The folder watch also fires for other files there (e.g. `clips.json` from M2); each event costs one small file read and a string compare.
