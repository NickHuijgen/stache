# 024: Testing `stache` inside Claude Code's sandbox, and why `.atomic` writes fail there

## What happened
With `sandbox.filesystem.allowWrite` set to Stache's `Inbox/` folder, `stache copy` still failed inside the sandbox: "You don't have permission to save the file … in the folder Clipboard". Two things looked like the cause but weren't: the `Read(~/Library/Application Support/Stache/**)` deny rule, and the `~` and space in the path. Both were ruled out by rerunning with `--setting-sources project` and an absolute path.

## Why
`Data.write(to:options: .atomic)` writes a temporary file somewhere other than the target folder, then moves it in. The sandbox only allows writes inside the allowed folder, so the first step is refused. A plain write into the allowed folder works.

## What to do
- Write files the sandbox must allow with `StachePaths.writeRequest`: a hidden temporary file in the same folder, then `rename`. Readers skip hidden files.
- To test in the sandbox from a session that doesn't have it on, start a headless session with it forced on and no way out:
  ```sh
  cd <scratch folder>
  claude -p --model sonnet --max-turns 4 \
    --settings '{"sandbox":{"enabled":true,"allowUnsandboxedCommands":false}}' \
    "Run exactly this Bash command once, unchanged, never outside the sandbox, and report its exit status and output verbatim: …" < /dev/null
  ```
  Add `--setting-sources project` and pass rules in `--settings` to rule out your user settings.
- `touch ~/somewhere` is not a sandbox test: the permission layer refuses paths outside the working folder before the sandbox is involved.
- In the current session, `ls` of the Stache folder is blocked by the Read deny rule. That's expected.
