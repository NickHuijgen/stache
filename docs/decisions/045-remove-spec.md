# 045: The spec is retired; README and decisions describe Stache

- **Status:** Accepted 2026-12-14
- **Area:** Process

## Context
`docs/SPEC.md` was the plan for v1: milestones M0–M4, the performance budgets, and a list of later ideas. All milestones are built, and many details have changed since (notes, images, the `stache` command, full-width drawer, settings). Each change was recorded in a decision, but the spec itself went out of date. Keeping an outdated spec next to the README misleads people and agents.

## Decision
- **Remove `docs/SPEC.md`.** It stays in git history.
- **What Stache does:** `README.md` describes it, and the README-sync rule (decision 041) keeps it current.
- **How and why:** `docs/decisions/` records it.
- **The performance budgets move into CLAUDE.md:**
  - bundle < 5 MB
  - idle memory < 40 MB
  - idle CPU ~0%
  - drawer open < 100 ms
  - no lag typing in a 5,000-line note

  `docs/lessons/014-measuring-budgets.md` explains how to measure them.
- **The workflow becomes "one feature per branch and PR"** instead of "one milestone".
- **Code comments that cited spec sections** now cite decisions, or nothing.
- **Older decisions and lessons keep their "SPEC §…" references:** they are history. To read a cited section: `git show $(git log --diff-filter=D --format=%h -1 -- docs/SPEC.md)^:docs/SPEC.md`.

## Ideas from the spec that aren't built yet
These are the spec's "later" items that are still open. They're not commitments.
1. **Send to Apple Notes:** create a note in a "Stache" folder through AppleScript. Needs the Automation permission. Never read Apple Notes' database.
2. **Global keyboard shortcut to open the drawer:** Carbon `RegisterEventHotKey`, which needs no permission. *Built: decision 050.*
3. **Auto-paste after choosing a clip:** synthesise ⌘V. Needs Accessibility permission, so it's opt-in.
4. **Choose the notes folder,** e.g. iCloud Drive (see the consequences in 036).
5. **Hide markdown syntax characters** when the cursor isn't on the line.

## Consequences
- New work starts from the README and the relevant decisions.
- A new idea gets its own decision when it's built, not a spec section.
