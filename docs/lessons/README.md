# Lessons learned

Things we learned the hard way while building Stache. One file per lesson; add a line here when you add a file.
Each lesson: what happened, why, what to do.

| # | Lesson | Area | Date |
|---|---|---|---|
| 001 | [Xcode setup needs a real terminal for sudo](001-xcode-setup.md) | Toolchain | 2026-12-10 |
| 002 | [Code signing with a free Personal Team](002-code-signing.md) | Signing | 2026-12-10 |
| 003 | [CI runs on a self-hosted runner on the Mac](003-ci-self-hosted-runner.md) | CI | 2026-12-10 |
| 004 | [Swift 6: main-actor constants as default arguments](004-swift6-default-arguments.md) | Swift | 2026-12-10 |
| 005 | [Swift 6: NSEvent monitors and Swift Testing gotchas](005-swift6-nsevent-monitors.md) | Swift | 2026-12-10 |
| 006 | [Test gestures from where the user actually is](006-test-gestures-where-users-start.md) | UX | 2026-12-10 |
| 007 | [Hosted unit tests launch the real app](007-hosted-tests-run-the-app.md) | Testing | 2026-12-10 |
| 008 | [`NSPasteboard.accessBehavior` has a hidden first state](008-pasteboard-access-default-state.md) | macOS API | 2026-12-10 |
| 010 | [`.none` in an array of optionals means `nil`](010-optional-none-in-tests.md) | Swift | 2026-12-10 |
| 011 | [NSTextStorageDelegate under Swift 6 strict concurrency](011-textstorage-delegate-swift6.md) | Swift | 2026-12-10 |
| 012 | [Building milestones in parallel worktrees](012-parallel-worktrees.md) | Process | 2026-12-10 |
| 013 | [An agent app can't rely on the SwiftUI Settings scene](013-agent-app-settings-window.md) | macOS API | 2026-12-10 |
| 014 | [Measuring the §7 performance budgets](014-measuring-budgets.md) | Performance | 2026-12-10 |
| 015 | [Settings window sizing, checking UI without Screen Recording, and keeping system state in sync](015-settings-window-layout.md) | SwiftUI / AppKit | 2026-12-10 |
| 016 | [Bringing an agent app's window to the front](016-agent-app-window-to-front.md) | macOS API | 2026-12-10 |
| 017 | [Swift Testing: rethrowing calls inside `#expect`](017-swift-testing-rethrows-in-expect.md) | Swift | 2026-12-10 |
| 018 | [Local `xcodebuild test` needs a generated Info.plist for the test target](018-test-target-info-plist.md) | Toolchain | 2026-12-13 |
| 019 | [Scrolling a SwiftUI list to the top: use `ScrollPosition`, not a marker view](019-scroll-to-top.md) | SwiftUI | 2026-12-13 |
| 020 | [Checking the drawer UI from the terminal](020-checking-the-drawer-ui.md) | Testing | 2026-12-13 |
| 021 | [A command-line target named like the app breaks `@testable import`](021-cli-target-module-name.md) | Toolchain | 2026-12-14 |
| 022 | [Launching Stache right after `make install` can fail with -600](022-launch-right-after-install.md) | Toolchain | 2026-12-14 |
| 023 | [A button inside a row with tap gestures fires late and fires the row too](023-buttons-inside-tappable-rows.md) | SwiftUI | 2026-12-14 |
| 024 | [Testing `stache` inside Claude Code's sandbox, and why `.atomic` writes fail there](024-testing-in-claude-codes-sandbox.md) | Claude Code | 2026-12-15 |
| 025 | [Letting an agent see and use Stache](025-letting-an-agent-test-the-app.md) | Testing | 2026-12-15 |
| 026 | [A bare F-key global hot key didn't fire on macOS 27](026-function-key-hot-keys.md) | Hot keys | 2026-12-15 |
| 027 | [A synthetic Shift-Tab key event arrives as `insertTab:`](027-synthetic-shift-tab.md) | Testing | 2026-12-29 |
| 028 | [Xcode doesn't run in Claude Code's sandbox, and exclusions only cover plain commands](028-xcode-in-the-sandbox.md) | Claude Code | 2026-12-29 |
