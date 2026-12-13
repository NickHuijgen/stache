# 003: CI runs on a self-hosted runner on the Mac

**What happened.** The first CI run on `macos-latest` was cancelled twice after 15 minutes without starting a single step. The annotation said: *"The job was not acquired by Runner of type hosted even after multiple attempts. Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times."* So the failure said nothing about the code, and we couldn't tell whether hosted runners have the macOS 27 SDK (SPEC §12). Hosted macOS minutes also cost 10× on private repos.

**Why.** GitHub had no free hosted macOS arm64 runners. This was not a problem in the workflow or the code.

**What to do.** CI uses a self-hosted runner on the dev Mac, which already has Xcode 27 and the macOS 27 SDK.
- The runner lives in `~/actions-runner-stache` (outside the repo), is registered to `NickHuijgen/stache` only, and has the label `stache-mac`.
- **It only runs when started, and it stops when the Claude Code session that started it ends.** The user won't remember to start it, so the agent checks before every push/PR (`pgrep -f Runner.Listener`) and starts it in the background if needed (rule in CLAUDE.md → Workflow):
  ```
  ~/actions-runner-stache/run.sh
  ```
  (Ctrl-C to stop.) Jobs wait in the queue until it is running.
- To run it permanently instead: `cd ~/actions-runner-stache && ./svc.sh install && ./svc.sh start`.
- The workflow must not use `sudo` (it would hang on a password prompt). It sets `DEVELOPER_DIR` instead of calling `xcode-select`.
- Builds use `CODE_SIGNING_ALLOWED=NO` and a DerivedData folder in `$RUNNER_TEMP`, so CI never touches the local signing setup or `build/`.
- Re-register after the Mac is reinstalled or the runner is removed:
  ```
  TOKEN=$(gh api -X POST repos/NickHuijgen/stache/actions/runners/registration-token -q .token)
  ./config.sh --url https://github.com/NickHuijgen/stache --token "$TOKEN" --labels stache-mac --replace
  ```

**How to spot it.** A cancelled job with **no steps** and a "not acquired by Runner" annotation is a runner problem, not a test failure. Check the annotations first:
```
gh api repos/NickHuijgen/stache/check-runs/<job-id>/annotations -q '.[].message'
```
