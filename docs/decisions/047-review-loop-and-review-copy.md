# 047: Every PR is reviewed by a separate agent, which tests a review copy of Stache

- **Status:** Accepted 2026-12-15
- **Area:** Process / Tooling

## Context
Agents write most of Stache's changes. Unit tests and the author's own checks missed bugs before: lesson 020 is a case where only a look at the real drawer showed one. The user wants every PR checked before merging by a separate agent that can see and use the app, with its feedback going back to the author until they both agree.

The first attempt drove the installed Stache through computer use, swapping the user's data for demo data during the review. It showed four problems:
- **Computer use doesn't list a menu-bar-only app,** so it couldn't find Stache at all.
- **It asks the user to allow the app in every session.** That prompt is a safety control that can't be turned off or answered by an agent.
- **The swap touched the user's Stache.** During the review their app showed demo data, what they copied went into the demo history and was thrown away, and an interrupted run left their data parked in a backup folder.
- **The drawer took the user's keyboard.** It's a non-activating panel that becomes key, so keystrokes typed in another app landed in its search field.

## Decision
- **The review loop** (`.claude/skills/pr-review-loop/`):
  - The author agent (the lead) starts a `stache-reviewer` agent (`.claude/agents/stache-reviewer.md`) with only the PR number, the head commit and the "how to try it" steps.
  - The reviewer can't edit code. It reads the diff against the rules, runs the tests and uses the app. It reports a verdict (`APPROVE`, `CHANGES_REQUESTED` or `BLOCKED`) and numbered findings.
  - The lead answers every finding ("fixed in …" or "disagree: …") through SendMessage, so the same reviewer re-checks with its context. This repeats until the reviewer approves the current head and the lead has no objection.
  - The user is asked when a finding is still disputed after two rounds, after five rounds, or on `BLOCKED`.
  - The result is posted on the PR as a comment, including what the user must still check by hand. A later commit voids the approval.
- **The review copy:** the current checkout built with the bundle ID `app.stache.Stache.review` ("Stache Review"), signed ad hoc, in `build-review/`. `StacheInstance` tells the code which copy it is. The `stache` command is pointed at the review copy with `STACHE_INSTANCE=review`. The review copy:
  - keeps its own data folder (`~/Library/Application Support/Stache Review`, reset to demo data at every `start`) and its own settings;
  - uses a private named pasteboard instead of the system clipboard;
  - has no menu bar icon and no top-edge gesture, and has a Dock icon instead;
  - has a drawer that is never key, sits at normal window level behind the user's windows, and doesn't close on the user's clicks elsewhere;
  - opens on the screen named in its `reviewScreen` setting, so both the laptop screen and the ultrawide can be checked.
- **Seeing and driving it without computer use** (`ReviewAutomation`, review copy only): `scripts/review/review-app.sh` drops a JSON request in the review copy's `Automation/` folder, and the app carries it out on its own drawer:
  - screenshots (the drawer rendered to PNG);
  - a list of its accessibility elements;
  - clicks, typing, keys and scrolling, delivered inside the app.

  These are plain files, like the inbox (decision 038): no networking. Clicks are queued as events (`NSApp.postEvent`), not sent directly, because the editor's mouse tracking waits for the mouse-up.
- **Scripts quit and launch Stache by bundle ID and path,** never by name, because both copies' executables are called `Stache` (`scripts/lib/stache-app.sh`, the Makefile).

## Why
- The user's Stache, data, clipboard and keyboard are never touched, and no permission prompt appears in any session.
- The reviewer sees the real SwiftUI views, at each screen's real width.
- A fresh agent with only the PR, and the obligation to answer each finding, gives an actual second opinion instead of the author's own story.

## Consequences
- The review copy's screenshots show a plain background where the drawer is frosted, and its clicks are synthesized. Its code paths for the menu bar icon, the top-edge gesture and the system clipboard aren't exercised. The reviewer lists what the user must check by hand instead.
- **Keys reach the drawer's own shortcuts and the note editor, but not SwiftUI key handling** (`.onKeyPress`, such as the clipboard list's arrows and Return). That needs the window to be key, which would take the user's keyboard. Those keys are on the reviewer's "check by hand" list.
- **Clipboard:** what Stache records and writes uses the private pasteboard. ⌘C, ⌘X and ⌘V sent to the note editor through `ReviewAutomation` use it too. Text fields' own copy and paste would use the system clipboard, so the automation refuses them there.
- Buttons and rows built from plain SwiftUI views don't show up in `elements`. The reviewer clicks them by position from a screenshot.
- `ReviewAutomation` ships in the real app's binary, but only the review copy creates it.
- A review takes several minutes and an extra build in `build-review/`.
