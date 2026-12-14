# 022: Launching Stache right after `make install` can fail with -600

**What happened.** `make screenshot` runs `make install`, which replaces `/Applications/Stache.app` and opens it. The screenshot script then quit it and relaunched it straight away. Two things failed:
- `osascript … tell application "Stache" to quit` reported "Application isn't running (-600)". With `set -e`, that stopped the script.
- `open -a Stache` printed `_LSOpenURLsWithCompletionHandler() failed … error -600`, and nothing launched.

A few seconds later, `open -a Stache` worked normally, and there was no crash report.

**Why.** Right after the bundle is replaced, Launch Services is still registering the new copy, and the previous instance may be half started. Neither is a real failure.

**What to do.**
- **Treat a failed quit as "already quit":** `osascript … || true`, then check `pgrep -x Stache`.
- **A failed `open` can still start the app, without the arguments you passed** (`--open-drawer`). Count a launch only when `open` itself succeeded, and quit any stray copy before retrying. Otherwise the script captured an empty backdrop.
- **Launch with retries:** `scripts/screenshot/take.sh` has `launch_stache`. It tries `open` up to five times and waits until `pgrep` sees the process.
- **Never conclude "the new build crashes" from a -600 alone.** Launch once more and look in `~/Library/Logs/DiagnosticReports/` first.
