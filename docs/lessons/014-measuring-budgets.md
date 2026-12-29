# 014: Measuring the §7 performance budgets

How each budget was measured in M4 (2026-12-10), so it can be repeated after changes.

| Budget | How | Result (M4) |
|---|---|---|
| Bundle < 5 MB | `du -sh /Applications/Stache.app` | 1.1 MB |
| Idle memory < 40 MB | `footprint -p $(pgrep -x Stache)` (not RSS: RSS counts shared system frameworks and showed ~85 MB) | 23 MB |
| Idle CPU ~0% | CPU time over 60 s with the drawer closed and polling active: `ps -o cputime= -p $(pgrep -x Stache)` before/after; `top -l 2 -s 10 -pid … -stats pid,cpu,idlew` | 0.05 s per 60 s (~0.08%) |
| Open latency < 100 ms | `DrawerController` logs "Drawer first frame after N ms" (debug level) and emits an os_signpost interval "Open" (subsystem `app.stache.Stache`, category `Drawer`). Live: `/usr/bin/log stream --level debug --predicate 'subsystem == "app.stache.Stache"'`, or Instruments → os_signpost | first open after launch: 132 ms before prewarming, 18 ms after; later opens 0–21 ms |
| Typing in 5,000 lines | `MarkdownStylerTests` performance test: a full pass over 5,000 lines ~30 ms (Debug); one keystroke restyles one line, < 5 ms | OK |

**Re-measured 2026-12-14** (after images, notes and the `stache` command), with real data loaded: bundle 2.1 MB, idle footprint 31 MB, 0.12 s CPU per 60 s. These are the numbers in the README's "Lightweight and private" section: update both together.

**Watch out.** Debug-level logs aren't saved, so `log show` after the fact finds nothing. Stream them live while reproducing. The latency measured is from `show()` to the first display of the panel. It doesn't include the gesture detection window itself (up to 150 ms of the user scrolling).

**zsh gotcha.** In zsh, `log` is a shell builtin, so `log stream …` fails with "too many arguments". Use `/usr/bin/log`.

**Re-measured 2026-12-29** (after the mustache app icon, decision 053): bundle 3.0 MB (the icon is about 0.3 MB of it). Memory and CPU not re-measured: the icon is one static image, drawn once.
