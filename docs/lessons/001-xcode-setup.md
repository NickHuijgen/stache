# 001: Xcode setup needs a real terminal for sudo

**What happened.** Only the Command Line Tools were installed, so `xcodebuild` failed. After installing Xcode, `sudo xcode-select -s …` run through Claude Code's `!` prefix failed with "a terminal is required to read the password". Builds then stopped on "You have not agreed to the Xcode license agreements".

**Why.** `sudo` needs an interactive terminal to ask for the password, and the `!` prefix doesn't provide one. A fresh Xcode also needs its license accepted before `xcodebuild` will run.

**What to do.**
- Run these yourself in Terminal.app (not via `!`):
  ```
  sudo xcode-select -s /Applications/Xcode.app
  sudo xcodebuild -license accept
  ```
  Opening Xcode once and accepting the prompt also works.
- Without sudo, a single command can use Xcode via `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- XcodeGen comes from Homebrew: `brew install xcodegen`.
