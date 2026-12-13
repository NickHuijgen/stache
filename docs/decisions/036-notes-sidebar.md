# 036: Multiple notes with a collapsible sidebar

- **Status:** Accepted 2026-12-13. Changes SPEC §6.1 ("one scratchpad"; builds part of §9.4). Supersedes the file location in [025](025-scratchpad-persistence.md); its save, watch and conflict rules still apply to each note.
- **Area:** Feature / Architecture

## Context
The user wants several notes, like Apple Notes. They should appear as vertical tabs in a sidebar that can be collapsed, because it takes space from the editor. Each tab has a title that you can add, and shows "(untitled)" when there is none.

## Decision
- **Storage:** `~/Library/Application Support/Stache/Notes/`, one `<uuid>.md` per note holding the **body**, and `index.json` with the tab order, the selected note and every note's **title** ("" when untitled). On first launch the old `scratchpad.md` is moved in as the first note. `.md` files that aren't in the index, for example ones added in Finder, are shown on top. Index entries that have no file are dropped, and a note that gets a title gets an empty file straight away so it survives a relaunch.
- **Title is its own field, always shown as an editable header** above the text, in level-1 heading size. An untitled note shows "(untitled)" in both places: as the header's placeholder and in the sidebar (one shared label, `NoteItem.untitledLabel`, so they can't drift apart). Return, Tab or ↓ moves into the text. Titles update live in the sidebar and are saved with the index.
- **Converting old notes:** a note that has no title entry yet and starts with a `# heading` gets that heading moved into its title. The heading line and the blank lines after it are removed from the file, and the file keeps its modification date. Each note is converted only once, because after that it has an entry, even an empty one, so an untitled note can still start its body with a heading.
- **The index is never written before `load()` finishes.** Until then the list is empty, and quitting during launch would otherwise wipe every title.
- **Sidebar:** 210 pt wide, between the clipboard and the editor. Each row shows the title, then the date and the preview (the first non-blank line with its markdown markers removed). It is a hand-built `ScrollView` + `LazyVStack`, not `List`: in the drawer panel `List` didn't reliably redraw changed rows, its double-click action never fired, and a drop above the first row moved the note to the bottom. Clicking a row opens the note and moves the cursor into it. Double-click (or Rename in the context menu) edits the title inline. Drag to reorder: the note moves live as it passes over other rows, so a drop outside the list keeps the order reached. New notes go on top. ⌘N (or the new note button) focuses the new note's title header.
- **Collapsed:** a 38 pt rail with the same two buttons in the same place. The state is the `notesSidebarCollapsed` setting.
- **Shortcuts (drawer-wide, in the drawer's key monitor):** ⌘N new note; ⌃Tab / ⌃⇧Tab and ⇧⌘] / ⇧⌘[ next / previous; ⌥⌘S toggle the sidebar.
- **One editor, one live document.** `NotesLibrary` owns only the open note's `ScratchpadDocument`, and with it the only file watcher. The text view (`NoteEditor`) swaps documents in place in a single main-actor step. The note you leave gets its final text, saves if it has unsaved edits, and stops watching. Each note keeps its cursor and selection for the session. Undo history does not carry across notes.
- **Live sidebar preview:** the editor reads the first 2,000 UTF-16 units of the text per keystroke. The sidebar row changes only when the preview actually changes.
- **Empty notes are kept.** An earlier version removed a note with no title and no text when you left it, as Apple Notes does. The user found it confusing that a note they had just made disappeared, so that was dropped. A new note gets its (empty) file straight away so it survives a relaunch. ⌘N still reuses an empty note that is already on top instead of stacking more of them.
- **Delete moves the note to the macOS Trash**, with no confirmation, because it can be recovered. Before moving it, Stache renames the file in the notes folder to the note's title, or the start of its text, or "(untitled)" (`Groceries.md`, `Groceries 2.md` if taken). It writes the title back as the first line (`# Groceries`), and uses the editor's live text so typing not yet saved is kept. Finder's Put Back returns the file to the notes folder. On the next launch any `.md` file there that isn't named `<uuid>.md` is renamed and becomes a note, and its leading heading becomes the title again. A note with no title and no text is deleted outright. Deleting the last note leaves one empty note.

## Why
- **Title as a separate field:** the user wanted the title always visible at the top as an editable header. The first version took the title from a leading `# heading`. A header that is always there would then show the title twice, and an untitled note would have no header at all. Keeping the title in the index leaves the `.md` files as pure bodies.
- **Manual order instead of most recent first:** tabs that jump around while you type break muscle memory. Apple Notes needs pinning to solve that.
- **Swapping documents in one text view** instead of rebuilding it with `.id()`: no SwiftUI update timing between "note A detached" and "note B attached", so no keystroke can land in the wrong note. It also costs less than rebuilding TextKit.

## Consequences
- A `.md` file opened elsewhere doesn't carry its title. If notes move to a user-chosen folder (§9.4), titles may have to move into the files, for example as front matter or file names.
- The header is pinned: it stays visible while the text scrolls, and takes about 40 pt of height.
- A note put back from the Trash appears on the next launch, not right away: the folder isn't watched for new files.
- Notes that aren't open are not watched. A change made elsewhere shows when you open the note or on the next launch.
- Not built yet: search across notes, pinning, and choosing the folder (§9.4).
