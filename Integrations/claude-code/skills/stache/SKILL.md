---
name: stache
description: Put text on the user's clipboard, or add to, append to, list or read notes in Stache (the user's menu-bar clipboard + notes app), with the `stache` command. Use when the user says "copy this/that", "put it on my clipboard", "save this as a note", "add this to my <name> note", or asks what is in their Stache notes.
---

# Stache: clipboard and notes from Claude Code

`stache` is on the PATH (installed with the Stache app). Run it with Bash. Run `stache --help` for the full syntax.

## Clipboard

Copy exactly what the user asked for: no surrounding explanation, no markdown code fences, no trailing commentary. Use a quoted heredoc so nothing gets expanded, with a delimiter that can't appear in the text:

```sh
stache copy <<'STACHE_END'
kubectl rollout restart deployment/api
STACHE_END
```

After copying, say in one short line what is on the clipboard. Don't print the whole text again unless it is short.

## Notes

Notes are addressed by **ID**, never by title: titles can change and repeat.

- New note. The body is markdown; the title is separate, so don't start the body with `# Title`. It prints the new note's ID; remember it, so you can append to that note later in the session without listing:
  ```sh
  stache note add --title "Deploy steps" <<'STACHE_END'
  1. Build
  2. Ship
  STACHE_END
  ```
- Add to the end of an existing note:
  ```sh
  stache note append 31A1CD49-8621-4617-8370-677C98ABC010 <<'STACHE_END'
  - eggs
  STACHE_END
  ```
  Use `append` when the user names a note that exists ("add to my groceries note"), otherwise `add`. For a note you didn't create in this session, find its ID with `stache note list`. The user is asked to approve that; it's expected. If no title fits, or several do, ask the user which note they mean. Don't guess, and don't silently create a new note instead.
- `stache note list` prints `ID<tab>Title` per note, in sidebar order. `stache note read ID` prints one note.
  **Only list or read notes when the user asks about their notes or names a note to add to.** Never read them to gather context on your own.

## If `stache` fails

Keep the heredoc form: it is the one that passes any text through unchanged. Don't rewrite the text as a quoted argument, and don't ask to run `stache` outside the sandbox. If it fails with a permission or "not permitted" error, or says Stache isn't running and the clipboard can't be reached, tell the user what it printed. Claude Code's sandbox needs to allow writing to `~/Library/Application Support/Stache/Inbox` (see Stache's `Integrations/claude-code/README.md`), or the Stache app needs to be running.

There is no command to replace or delete notes, and don't edit the files in `~/Library/Application Support/Stache/` directly. Stache applies changes itself and marks the note with a dot until the user opens it. If Stache isn't running, the change is applied when it next starts (the command says so).
