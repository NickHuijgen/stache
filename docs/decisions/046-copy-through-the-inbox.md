# 046: `stache copy` goes through the app, so the command works in Claude Code's sandbox

- **Status:** Accepted 2026-12-15. Supersedes the `stache copy` part of 038; the rest of 038 stands.
- **Area:** Feature / Security

## Context
Claude Code can run Bash commands in a sandbox that only lets them write to the project folder and a temporary folder. `stache copy` wrote the general pasteboard itself, which the sandbox blocks, and `stache note` writes into `~/Library/Application Support/Stache/Inbox/`, which it also blocks by default.

The first workaround was `sandbox.excludedCommands: ["stache*"]`, which runs `stache` outside the sandbox. It had two problems:
- Claude Code keeps some command shapes sandboxed even when an entry matches. The skill's quoted heredoc (`stache copy <<'STACHE_END'`) is one of them, so copies kept failing. The only way around that was passing text as a single-quoted argument, which breaks on text containing `'`.
- The docs say an excluded command runs with your full access and that `excludedCommands` "isn't a security boundary". `stache*` without a space may also match other commands that start with "stache".

Chaining (`stache copy x && rm -rf y`) was not a problem: an exclusion only applies when every command in the call matches, and permission rules check each part separately.

## Decision
- **`stache copy` drops the text in `Inbox/Clipboard/`** as a UTF-8 `.txt` file, named by timestamp like note requests. Stache watches that folder (`ClipboardInbox`, one kernel event source), writes the newest request to the general pasteboard as plain text, then removes the files. The write carries no `stacheInternal` marker, so the clipboard monitor records it like any copy, as before.
- **The command waits up to 1 s** for the file to go. If Stache hasn't taken it (it isn't running), the command removes the request and writes the pasteboard itself, as it used to. Outside the sandbox that always works; inside it fails with a message that says why the inbox couldn't be used.
- **Request files (notes and clipboard) are written with a hidden temporary file in the inbox, then renamed.** Foundation's `.atomic` writes its temporary file outside the folder, which the sandbox refuses (lesson 024).
- **Requests older than 5 s are discarded, not applied**, so a request left by a crashed command can't replace the clipboard at a later launch.
- **The sandbox setup is one folder:** `sandbox.filesystem.allowWrite: ["~/Library/Application Support/Stache/Inbox"]`. It covers note requests and clipboard requests. `stache note list` and `read` only read files, which the sandbox allows. No `excludedCommands` entry is needed, and `settings.example.json` has none.

## Why
- The command stays inside the sandbox in every form, heredoc included, and the skill keeps its quoted heredocs, which pass `'`, `$` and backticks through unchanged.
- The only extra access is writing request files into one folder, which only Stache reads.
- Stache is normally running, so copies get no slower in practice (about 80 ms).
- Tested in a headless Claude Code session with the sandbox forced on and unsandboxed retries off: a heredoc copy with `'`, backticks and `$HOME` arrived unchanged.

## Consequences
- When Stache isn't running, `stache copy` takes about 1 s longer before it falls back.
- Two copies made in the same instant: only the newer one reaches the clipboard, which matches what happened before.
- `stache note add` and `append` check whether Stache is running with `NSRunningApplication`. Inside the sandbox that check may wrongly say "Stache isn't running"; the request is still written and applied, so only the message is affected. Not verified yet.
