# CLAUDE.md

Stache is a lightweight native macOS menu-bar app: a drawer that slides down from the top of the screen with a clipboard history and markdown notes. `README.md` describes what it does; `docs/decisions/` records how and why. Read the decisions for the area you're changing before you start.

## Rules
- Swift 6, strict concurrency. SwiftUI for views, AppKit where needed (`NSPanel`, `NSStatusItem`, `NSTextView`).
- Target macOS 27 only, arm64 only. Do not add availability checks or backwards-compatibility code.
- **No third-party dependencies.** Ask before adding any package.
- Lightweight first: no networking, no background work beyond the 0.5 s pasteboard poll, no per-keystroke full-document work. Stay within the performance budgets: app bundle < 5 MB, idle memory < 40 MB, idle CPU ~0%, drawer open < 100 ms, no visible lag typing in a 5,000-line note. Measure as in `docs/lessons/014-measuring-budgets.md`.
- Never hand-edit `.xcodeproj`. Change `project.yml` and run `xcodegen generate`.
- Code shared by the app and the `stache` command lives in `Shared/` (compiled into both targets). The command never writes notes itself: it drops requests in the inbox for the app (decision 038).
- Keep logic testable: pasteboard access behind the `PasteboardReading` protocol; markdown styling as pure functions returning attribute ranges.
- Write unit tests for `ClipStore`, clipboard filtering, and `MarkdownStyler`.

## Commands
- Generate project: `xcodegen generate`
- Build: `make build`
- Test: `make test`
- Both print only errors, warnings and the result (full log: `build/xcodebuild.log`). Run them, and every other build tool, **plain: no pipes, redirects, `;` or `&&`** (see the sandbox rule below).
- Retake the README screenshot: `make screenshot` (see the workflow rule below)
- Review copy for testing (own data, clipboard and settings): `scripts/review/review-app.sh` (run it without arguments for its commands)
- Install locally: `make install` (copies the Release build to /Applications, links the `stache` command into `~/.local/bin`, and copies the Claude Code skill from `Integrations/claude-code/`)
- CI runner (self-hosted on this Mac): `~/actions-runner-stache/run.sh`. See the workflow rule below.

## Sandbox
- Bash commands run in Claude Code's sandbox (`.claude/settings.json`, decision 052): writes only inside the repo (plus Stache's `Inbox/` folders), network only to GitHub.
- The build tools can't run sandboxed (the Swift compiler's own macro sandbox can't nest), so `xcodebuild`, `xcodegen`, `make`, `scripts/review/review-app.sh`, `gh` and the CI runner are excluded. **An exclusion only applies to the command on its own:** with a pipe, redirect, `;` or `&&` it runs sandboxed and fails with "Operation not permitted". Run it plain instead of asking to leave the sandbox.
- Leaving the sandbox for anything else needs the user's yes.
- **The sandbox can't write `.claude/settings.json`, `.claude/agents/`, `.claude/skills/` or `.git/config`.** A git command that changes those files (switching branches, merging, pulling, `git branch -d`) fails halfway inside it and leaves the working tree mixed. Before such a command, check with `git diff --stat <target> -- .claude` whether `.claude/` differs; if it does, run the git command outside the sandbox (the user is asked) instead of retrying it sandboxed. Edit those files with the Edit tool, not from a script.

## Workflow
- Work one feature per branch and PR. Never commit directly to `main`.
- PR description: what was built, how to try it, anything deferred.
- **After a branch is merged, delete it on GitHub and locally** (`git push origin --delete <branch>`, `git branch -d <branch>`) in the same session, without asking. Leave no merged branches behind: check `git ls-remote --heads origin` against `gh pr list --state merged`.
- **Before pushing a branch or opening a PR, make sure the CI runner is running.** The user will not start it themselves. Check with `pgrep -f Runner.Listener`; if nothing is printed, start `~/actions-runner-stache/run.sh` as a background command (it keeps running until the session ends). Without it, PR checks sit in "queued" forever. Details: `docs/lessons/003-ci-self-hosted-runner.md`.
- **Every PR is reviewed before it's ready to merge.** Run the `pr-review-loop` skill: a separate `stache-reviewer` agent reviews the change and tests it in the review copy of Stache, and you fix or answer each finding until you both agree (decision 047). Only then tell the user the PR is ready, along with anything the reviewer says they must check by hand. A commit after the approval needs a new round.
  - Test your own work in the review copy too (`scripts/review/review-app.sh`), never by clicking around in the user's Stache.
- **Keep the README in sync.** The README is the public description of Stache. When a PR changes anything it describes, update the README in the same PR. That covers features, shortcuts, settings and defaults, requirements, install or signing steps, `make` targets, the `stache` command, file locations, the Claude Code integration, and the "Lightweight and private" claims.
  - Read the README before opening a PR and check it still matches.
  - If a change could affect the numbers in "Lightweight and private" (size, memory, CPU), re-measure them as in `docs/lessons/014-measuring-budgets.md`.
  - **The README promises Stache never connects to the internet.** Never add networking code, a network entitlement or a dependency that phones home. If a feature seems to need it, stop and ask the user first.
- **Keep the README screenshot current.** When a PR changes what the drawer looks like (layout, rows, sidebar, editor styling, colours, a new visible feature), run `make screenshot` before opening the PR. Look at `docs/images/drawer.png` and commit it with the change.
  - If the feature needs demo content to show up, edit `scripts/screenshot/demo_data.py`. Keep the content fictional.
  - The script briefly swaps the user's data for demo data and always restores it. If it reports that `~/Library/Application Support/Stache.backup-screenshot` exists, an earlier run was interrupted: stop and tell the user. Never delete that folder.
  - Details: decision 040.
- If a spec decision turns out to be impractical (e.g. an API behaves differently on macOS 27), stop and explain the trade-off instead of silently changing behaviour.

## Lessons
- Read `docs/lessons/README.md` before starting work: it records setup pitfalls (Xcode, signing, CI runner) and their fixes.
- When something costs real debugging time or turns out different from what we expected, add a lesson file `docs/lessons/NNN-short-name.md` (what happened / why / what to do) and a row in the index.

## Decisions
- Architectural and feature decisions live in `docs/decisions/` (index: `docs/decisions/README.md`). Read the relevant ones before changing an area.
- When a PR makes or changes a decision, add `docs/decisions/NNN-short-name.md` (status / context / decision / why / consequences) and a row in the index. Supersede old decisions instead of rewriting them.
