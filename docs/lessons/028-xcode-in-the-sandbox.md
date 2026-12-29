# 028: Xcode doesn't run in Claude Code's sandbox, and exclusions only cover plain commands

**What happened:** testing the project sandbox (decision 052), builds failed in stages. First "Operation not permitted" on the user temp folder (`/var/folders/…/T`; wildcard paths for it didn't work, the exact path did) and on DerivedData. Then "Signing certificate is invalid", which was the sandbox blocking macOS's trust service, not a bad certificate. Finally `sandbox-exec: sandbox_apply: Operation not permitted` with "external macro implementation type … could not be found".

**Why:** the Swift compiler sandboxes its macro plugins with `sandbox-exec`, and macOS doesn't allow a sandbox inside a sandbox. Every Stache build uses macros. Separately, an `excludedCommands` entry only takes a command out of the sandbox when it runs on its own: `xcodebuild … | tail`, `> log 2>&1`, `;` and `&&` keep it sandboxed.

**What to do:**
- Run build tools plain (`make build`, `make test`, which filter their own output). If one fails with "Operation not permitted", check the command shape before asking to leave the sandbox.
- To test sandbox settings, start a headless session with only the project settings. The prompt must come before `--allowedTools`, or it is read as a tool name:
  ```sh
  claude -p "Run exactly: …" --model sonnet --setting-sources project --allowedTools Bash < /dev/null
  ```
  From a sandboxed session, `claude` itself needs to leave the sandbox (it talks to Anthropic's API).
- **Git and Claude's own files.** The sandbox protects `.claude/settings.json`, `.claude/agents/`, `.claude/skills/` and `.git/config` from Bash. Merging the sandbox branch, `git checkout main` ran sandboxed: it switched branches but couldn't remove `.claude/settings.json` or restore the reviewer agent file ("unable to unlink … Operation not permitted"), and the merge then refused to overwrite them. `git branch -d` also warned it couldn't update `.git/config`. Fix: check that the leftover files match the target (`git diff --quiet <target> -- <file>`), then run the checkout/merge outside the sandbox. Next time, check `git diff --stat <target> -- .claude` first and run the git command outside the sandbox from the start.
- **Other tools that use the system temp or cache folder fail sandboxed too:** `swiftc` (pass `-module-cache-path build/ModuleCache`, as `make icon` does) and `sips` (it writes through `/var/folders/…/T`). `NSWorkspace.icon(forFile:)` returns a generic placeholder in the sandbox, because the icon service is blocked: check app icons outside it.
- **Don't `cd` into `build/`, least of all into an `.app`.** Claude Code creates a `.claude/.cc-writes` folder in a working directory it moves into. Inside `Stache.app/Contents` that broke code signing ("bundle format unrecognized … In subcomponent: …/Contents/.claude"). Use absolute paths or `git -C` / `make -C` instead.
- Xcode prints CoreSimulator/DVTPlugIn errors on every run on this Mac; they're a local Xcode/macOS mismatch, not the sandbox.
