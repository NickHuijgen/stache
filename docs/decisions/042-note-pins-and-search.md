# 042: Pinning and searching notes

- **Status:** Accepted 2026-12-14. Adds to 036 (notes sidebar).
- **Area:** Feature

## Context
The user wants to pin notes and search them, with pinning working like clipboard pins (decisions 020, 032). For now, search matches titles and exact IDs only.

## Decision
- **Pinning, like clips:**
  - A **Pinned** section sits at the top of the sidebar.
  - The rest goes under a **Notes** header, shown only when something is pinned (the clipboard does the same with "Recent").
  - On hover, a pin / pin.slash button appears at the row's top right. It's an overlay outside the row's tap gestures (lesson 023), and the move between sections animates. The context menu has **Pin** / **Unpin**.
  - At most **20** pins, the same cap as clips. At the cap the button is disabled and its tooltip says why.
- **Where notes go:**
  - Pinning moves a note to the top of the Pinned section; unpinning moves it to the top of the other notes.
  - Dragging reorders within a section only; a drop across sections is ignored.
  - New notes (⌘N and `stache note add`) go on top of the unpinned notes, below the pins.
  - ⌃Tab follows the sidebar order, pins first.
- **Storage:** `index.json` keeps `order` in sidebar order (pins first), plus a `pinned` list of IDs. Loading puts pinned notes first and keeps each section's order. Older index files without `pinned` load unchanged. `stache note list` prints the sidebar order, so pins come first there too.
- **Search:** a **Search notes** field under the sidebar toolbar.
  - **Matching:** a note matches when its title contains the query (case-insensitive) or the query is exactly its ID (any case). Bodies aren't searched yet.
  - **Results:** they keep the sections and their order. "No matches" shows when nothing matches.
  - **Keys:** ↑ / ↓ open the previous or next match, and Return moves the cursor into the open note (`NotesLibrary.search` is a pure function, tested).
  - **No dragging while filtering:** reordering a filtered list would move notes relative to hidden ones.
  - **⌘N clears the search,** so the new note is visible.

## Why
- Matching the clipboard's pin behaviour means one mental model.
- Exact-ID search connects to `stache note list`. A partial ID would match too much by accident.
- Keeping pins first in `order` means the command needs no changes.

## Consequences
- No keyboard shortcut for pinning a note yet. ⌘P belongs to the clipboard list, and in the editor it would clash with Print.
- Searching note bodies is a natural next step. It would need reading files that aren't open, or keeping their text in memory.
