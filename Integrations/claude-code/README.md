# Claude Code integration

Lets Claude Code put text on your clipboard and add to your Stache notes with the `stache` command (decision 038).

- `skills/stache/SKILL.md` tells Claude when and how to use `stache`. `make install` copies it into every Claude Code config folder it finds (`$CLAUDE_CONFIG_DIR`, `~/.claude`, `~/.claude-*`).
- `settings.example.json` has permission rules to merge into your user `settings.json` by hand:
  - Copying and adding notes run without asking.
  - Listing and reading notes ask every time.
  - Reading the Stache folder directly is denied, so `stache note read` (which asks) is the only way in.
  - If you use Claude Code's sandbox: it may write to `~/Library/Application Support/Stache/Inbox/` and nowhere else in the Stache folder. Every change, including `stache copy`, is a file dropped there for Stache to apply (decision 046). Don't add `stache` to `sandbox.excludedCommands`: it isn't needed, and an excluded command runs with your full access.
