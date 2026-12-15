# 038: A `stache` command for Claude Code: clipboard and notes through an inbox

- **Status:** Accepted 2026-12-14. Adds to 036 (notes); the save and conflict rules of 025 still apply. The `stache copy` part is superseded by 046 (copy goes through the app).
- **Area:** Feature / Architecture

## Context
The user wants Claude Code to put text on the clipboard and to add notes, instead of selecting text in the terminal. This is only needed in Claude Code. We compared a local MCP server with a plain command:
- Claude Code is good at shell commands, and a skill costs no context until it's used.
- MCP tool definitions sit in every session.
- An MCP server inside Stache would need networking, which the spec rules out.

## Decision
- **A `stache` command-line tool** (target `StacheCLI`, product `stache`), embedded in `Stache.app/Contents/Helpers/` and linked to `~/.local/bin/stache` by `make install`. Plain Swift with hand-written argument parsing; no packages.
  - `stache copy [TEXT]`: writes TEXT or stdin to the general pasteboard. Stache records it like any copy.
  - `stache note add --title T [TEXT]` (prints the new note's ID), `stache note append ID [TEXT]`: ask the app to make the change.
  - `stache note list` (`ID<tab>Title` per note), `stache note read ID`: read `index.json` and the note files directly.
  - No replace or delete.
- **Notes are addressed by ID, never by title.** Titles can be renamed between two commands and can repeat, so matching them could put text in the wrong note.
  - The ID is the note's existing UUID (its file name).
  - The command picks a new note's ID itself and sends it with the add request, so it can print the ID right away, even when Stache isn't running.
  - `append` and `read` accept IDs of adds still waiting in the inbox.
  - An add whose ID already exists is ignored, so a request applied twice can't duplicate a note.
  - An append to a deleted note recreates it under the same ID.
- **Only the app writes notes.** The command drops a `NoteRequest` JSON file in `~/Library/Application Support/Stache/Inbox/` (atomic, named by timestamp so requests stay in order). Stache watches that one folder (`FolderWatcher`, one kernel event source) and applies requests at launch and whenever one arrives.
  - **Why not write into `Notes/` directly:** `index.json` would get two writers, and appending to the open note would race the editor.
- **Applying a request:**
  - **add:** a new note on top.
  - **append, note not open:** read, append and write its file.
  - **append, note open:** through the editor as an undoable edit (`NoteEditor.append`), so typing that isn't saved yet is kept.
  - **append to a note deleted in the meantime:** becomes a new note with that title and ID.
  - Appended text always starts on a new line (`NoteText`).
  - The request file is removed only after the index (and the open note, if it changed) are written. The command waits up to 3 s for the removal and then prints "Done.", so a `list` or `read` straight afterwards sees the change. If Stache isn't running, the command says the request will be applied at the next launch.
- **"New" dot:** notes added or changed through a request get `isNew`, stored as `unread` in `index.json`. The sidebar shows an accent dot before the title, and the collapsed rail shows one on the sidebar toggle. It clears when the note is selected.
- **Claude Code side** (`Integrations/claude-code/`):
  - A user-level skill, `stache`. Its description triggers on "copy this", "save as a note", "add to my … note". `make install` copies it into every Claude Code config folder it finds.
  - A permissions example: copy, add and append are allowed; list and read ask every time; reading the Stache folder directly is denied.
  - The skill tells Claude to read notes only when asked.
- **Code shared by the app and the command** lives in `Shared/` and is compiled into both targets: paths, `NotesIndex`, `NoteRequest`, `NoteText`.

## Why
- One writer keeps the rules of 025 and 036 intact.
- The inbox works whether or not Stache is running, and costs nothing while idle.
- Plain files keep the command trivial to test and inspect.
- **Reading is gated by Claude Code's permission rules, not by Stache:** notes are plain files, so a switch in the app couldn't really stop reads.

## Consequences
- A crash between applying a request and removing it would apply it again at the next launch: a no-op for add, a repeated line for append. Rare.
- To append to a note it didn't create, Claude first needs `stache note list`, which asks for permission under the suggested rules. Moving `list` to "allow" removes that prompt, at the cost of Claude seeing note titles without asking.
- An append to a note that was just switched away from can, in a narrow window, be overwritten by that note's final save.
- Notes added by hand in Finder still show up only at the next launch. The inbox is the supported way in.
- No MCP server. If it's ever needed (for the Claude desktop app), it can be a thin layer that writes the same requests.
