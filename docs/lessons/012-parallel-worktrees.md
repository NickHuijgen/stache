# 012: Building milestones in parallel worktrees

**What happened.** M2 and M3 were built at the same time by separate Claude Code agents, each in its own git worktree (`.claude/worktrees/…`). Two things needed care:
1. A worktree-isolated agent refused a long multi-command shell script (a heredoc running Python that edited files), because it couldn't verify that the script stayed inside the worktree.
2. Both milestones touch the same few files (`DrawerView`, `DrawerController`, `AppDelegate`, the two doc indexes).

**What to do.**
- In a worktree agent, edit files with the Edit/Write tools and keep shell commands simple (one command, run from the worktree root).
- Give each parallel branch its own DerivedData (`-derivedDataPath build-m3`; `build-*/` is git-ignored) and don't run `make install`, which would clobber the other branch's app in /Applications.
- Agree up front who owns which pane or file, and keep the shared edits tiny (one line in `DrawerView`, one `.environment(...)` in `AppDelegate`). Pre-assign decision/lesson number ranges (M3 used decisions 025–030 and lessons 010–012; M2 the numbers below those) so the index files only conflict on appended rows.
- `DrawerController` now takes its SwiftUI content in `init(content:)`, so each feature adds its `.environment(...)` in `AppDelegate` without touching the controller.
