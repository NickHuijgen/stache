# CLAUDE.md

Stash is a lightweight native macOS menu-bar app: a drawer that slides down from the top of the screen with a clipboard history and a markdown scratchpad. The full spec is in `docs/SPEC.md`. Read it before starting a milestone.

## Rules
- Swift 6, strict concurrency. SwiftUI for views, AppKit where needed (`NSPanel`, `NSStatusItem`, `NSTextView`).
- Target macOS 27 only, arm64 only. Do not add availability checks or backwards-compatibility code.
- **No third-party dependencies.** Ask before adding any package.
- Lightweight first: no networking, no background work beyond the 0.5 s pasteboard poll, no per-keystroke full-document work. Keep the budgets in SPEC §7.
- Never hand-edit `.xcodeproj`. Change `project.yml` and run `xcodegen generate`.
- Keep logic testable: pasteboard access behind the `PasteboardReading` protocol; markdown styling as pure functions returning attribute ranges.
- Write unit tests for `ClipStore`, clipboard filtering, and `MarkdownStyler`.

## Commands
- Generate project: `xcodegen generate`
- Build: `xcodebuild -scheme Stash -configuration Debug build`
- Test: `xcodebuild -scheme Stash test`
- Install locally: `make install` (copies the Release build to /Applications)

## Workflow
- Work one milestone (SPEC §11) per branch and PR. Never commit directly to `main`.
- PR description: what was built, how to try it, anything deferred.
- If a spec decision turns out to be impractical (e.g. an API behaves differently on macOS 27), stop and explain the trade-off instead of silently changing behaviour.
