# 052: Claude agents work in a project-level sandbox

- **Status:** Accepted 2026-12-29.
- **Area:** Process / Tooling

## Context
Agents (the main session and the `stache-reviewer` agent) run shell commands on the user's Mac. The rules that kept them away from the user's Stache data lived only in the user's own Claude settings. Stache has no dependencies, so an agent never needs the internet except GitHub.

## Decision
`.claude/settings.json` turns on Claude Code's sandbox for this project:
- **Bash commands run sandboxed** and are allowed without a prompt: writes only inside the repo (and Stache's `Inbox/` folders, for `stache copy`), network only to `github.com` and `api.github.com`.
- **Excluded, so they run outside the sandbox under the normal permission rules:** `xcodebuild`, `xcodegen`, `make`, `scripts/review/review-app.sh`, `gh` and the CI runner.
- **Leaving the sandbox for anything else asks the user** (`Bash(dangerouslyDisableSandbox:true)` is an ask rule), also in auto mode. Not strict mode: a short exclusion list plus a yes for the odd exception beats a long allowlist.
- The Stache permission rules move into the project too: `stache` commands allowed (`note read` asks), and `Read` and `Edit` denied on the user's real Stache data.
- `make build` and `make test` filter Xcode's output themselves (full log in `build/xcodebuild.log`), so agents never need to pipe it.

## Why
- **The build can't run sandboxed.** The Swift compiler runs macros (`@Observable`, `#Preview`, `@Test`) in its own `sandbox-exec`, and macOS doesn't nest sandboxes: "sandbox_apply: Operation not permitted". The compiler flag `-disable-sandbox` would work around it, but every build command would need it and it trades the compiler's sandbox for ours.
- **`gh` can't verify TLS in the sandbox** (macOS's trust service is blocked); opening it (`enableWeakerNetworkIsolation`) opens a way for data to leave, so `gh` is excluded instead.
- An exclusion only applies to a plain command: with a pipe, redirect, `;` or `&&` the command stays sandboxed. Agents habitually pipe `xcodebuild`; filtering in the Makefile removes the reason to.

## Consequences
- The sandbox covers everything except the build tools, which run this repo's own code.
- CLAUDE.md tells agents to run build tools plain, and the reviewer runs `make test`.
- `open` and `osascript` are blocked in the sandbox; `make install` and `review-app.sh` launch apps from outside it.
- Sandboxed commands can't see other processes (`ps`, `pgrep` of the user's apps); run such checks outside the sandbox with the user's yes.
- Test sandbox changes with a headless session loading only the project settings: `claude -p "…" --setting-sources project --allowedTools Bash` (lesson 028).
