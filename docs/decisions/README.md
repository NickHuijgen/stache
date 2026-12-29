# Decisions

Architectural and feature decisions for Stache, one file per decision (context → decision → why → consequences).
These files record what we chose and why. The original v1 spec (`docs/SPEC.md`) was retired in decision 045; older decisions still cite its sections ("SPEC §5.1"), which you can read in git history.

To change a decision, don't edit history: add a new file and mark the old one **Superseded by NNN**.

| # | Decision | Area | Status |
|---|---|---|---|
| 001 | [Native Swift 6 with SwiftUI + AppKit](001-native-swift-appkit-swiftui.md) | Architecture | Accepted (spec §2) |
| 002 | [Target macOS 27 and Apple Silicon only](002-macos27-arm64-only.md) | Platform | Accepted (spec §2) |
| 003 | [No third-party dependencies](003-no-dependencies.md) | Architecture | Accepted (spec §1) |
| 004 | [XcodeGen generates the Xcode project](004-xcodegen.md) | Tooling | Accepted (spec §2) |
| 005 | [Menu bar agent app with a status item](005-agent-app-status-item.md) | Feature | Accepted (spec §3), built in M0 |
| 006 | [Drawer is a non-activating NSPanel at status-bar level](006-drawer-nspanel.md) | Architecture | Accepted (spec §4.1), built in M0 |
| 007 | [Drawer geometry: below the menu bar, capped width, 40% height](007-drawer-geometry.md) | Feature | Partly superseded by 018 |
| 008 | [Clipboard: poll changeCount, store as one JSON file](008-clipboard-polling-json.md) | Architecture | Accepted (spec §5), M2 |
| 009 | [Choosing a clip copies it; the user presses ⌘V](009-manual-paste.md) | Feature | Accepted (spec §5.4) |
| 010 | [Scratchpad: NSTextView (TextKit 2) with a hand-written incremental markdown styler](010-scratchpad-textkit2-styler.md) | Architecture | Accepted (spec §6), M3 |
| 011 | [CI runs on a self-hosted runner on the dev Mac](011-ci-self-hosted-runner.md) | Tooling | Accepted 2026-12-10 |
| 012 | [Apple Development signing, team ID in a git-ignored xcconfig](012-signing-local-xcconfig.md) | Tooling | Accepted 2026-12-10 |
| 013 | [Bundle IDs and test framework](013-bundle-ids-and-tests.md) | Tooling | Accepted 2026-12-10; bundle IDs superseded by 034 |
| 014 | [Workflow: one milestone per branch and PR; docs for lessons and decisions](014-workflow-milestones.md) | Process | Accepted 2026-12-10 |
| 015 | [The drawer content slides inside a panel that stays still](015-drawer-slide-inside-panel.md) | Architecture | Accepted 2026-12-10 (M1) |
| 016 | [Top-edge gesture detection rules](016-edge-gesture-detection.md) | Feature | Accepted 2026-12-10 (M1) |
| 017 | [Drawer closing rules](017-drawer-closing-rules.md) | Feature | Accepted 2026-12-10 (M1) |
| 018 | [Drawer spans the full screen width](018-drawer-full-width.md) | Feature | Accepted 2026-12-10 (M1) |
| 019 | [Pasteboard access: four states, one user-initiated read](019-pasteboard-access-states.md) | Feature / privacy | Accepted 2026-12-10 (M2) |
| 020 | [Clip store rules (order, caps, dedupe, persistence)](020-clip-store-rules.md) | Architecture | Accepted 2026-12-10 (M2) |
| 021 | [Copy-back and skipping Stache's own writes](021-copy-back-and-own-writes.md) | Feature | Accepted 2026-12-10 (M2) |
| 022 | [Clip list keyboard handling lives on the search field](022-clip-list-keyboard-focus.md) | Feature | Accepted 2026-12-10 (M2) |
| 025 | [Scratchpad persistence: who owns the text, when it saves, who wins a conflict](025-scratchpad-persistence.md) | Architecture | Accepted 2026-12-10 (M3); file location superseded by 036 |
| 026 | [Incremental markdown styling with a stored fence state](026-incremental-markdown-styling.md) | Architecture | Accepted 2026-12-10 (M3) |
| 027 | [Scratchpad text view: shortcuts, plain text, substitutions, focus](027-scratchpad-text-view-behaviour.md) | Feature | Accepted 2026-12-10 (M3) |
| 028 | [List editing, checkboxes and links](028-list-editing-checkboxes-links.md) | Feature | Accepted 2026-12-10 (M3) |
| 029 | [Settings window owned by AppKit; settings in UserDefaults with clamped accessors](029-settings-window-and-storage.md) | Architecture | Accepted 2026-12-10 (M4) |
| 030 | [What each setting does](030-settings-behaviour.md) | Feature | Accepted 2026-12-10 (M4) |
| 031 | [Settings window layout: toolbar tabs, hand-built grouped sections](031-settings-window-layout.md) | Feature | Accepted 2026-12-10 (M4) |
| 032 | [Current clip on top, click to edit, live updates](032-current-clip-and-editing.md) | Feature | Accepted 2026-12-10 |
| 033 | [Images in the clipboard history](033-clipboard-images.md) | Feature / Architecture | Accepted 2026-12-10 |
| 034 | [Rename the app to Stache](034-rename-to-stache.md) | Product / Tooling | Accepted 2026-12-13 |
| 035 | [Image thumbnails: bounded size, click to expand](035-image-thumbnail-size-and-expand.md) | Feature | Accepted 2026-12-13 |
| 036 | [Multiple notes with a collapsible sidebar](036-notes-sidebar.md) | Feature / Architecture | Accepted 2026-12-13 |
| 037 | [Clipboard search also matches the source app's name](037-search-by-source-app.md) | Feature | Accepted 2026-12-14 |
| 038 | [A `stache` command for Claude Code: clipboard and notes through an inbox](038-stache-command-line-tool.md) | Feature / Architecture | Accepted 2026-12-14 |
| 039 | [Making the repo public: README, unsigned builds, and protecting the self-hosted runner](039-public-repo.md) | Tooling / Security | Accepted 2026-12-14 |
| 040 | [The README screenshot is generated by a script](040-readme-screenshot.md) | Tooling / Docs | Accepted 2026-12-14 |
| 041 | [The README stays in sync, and it promises Stache is offline](041-readme-in-sync-and-offline-promise.md) | Process / Privacy | Accepted 2026-12-14 |
| 042 | [Pinning and searching notes](042-note-pins-and-search.md) | Feature | Accepted 2026-12-14 |
| 043 | [Drawer opacity: a tint over the frosted material, as a setting](043-drawer-opacity.md) | Feature | Accepted 2026-12-14 |
| 044 | [Collapsing the notes list animates, and the rail shows the notes](044-collapsed-sidebar-rail.md) | Feature | Accepted 2026-12-14 |
| 045 | [The spec is retired; README and decisions describe Stache](045-remove-spec.md) | Process | Accepted 2026-12-14 |
| 046 | [`stache copy` goes through the app, so the command works in Claude Code's sandbox](046-copy-through-the-inbox.md) | Feature / Security | Accepted 2026-12-15 |
| 047 | [Every PR is reviewed by a separate agent, which tests a review copy of Stache](047-review-loop-and-review-copy.md) | Process / Tooling | Accepted 2026-12-15 |
| 048 | [Scrolling in the clip editor stays in the editor](048-clip-editor-keeps-its-scrolling.md) | Feature | Accepted 2026-12-15 |
| 049 | [A markdown cheat sheet in the notes pane](049-markdown-help.md) | Feature | Accepted 2026-12-15 |
| 050 | [A global keyboard shortcut opens the drawer (⌃⌥Space by default)](050-open-shortcut.md) | Feature | Accepted 2026-12-15 |
| 051 | [List bullets and checkboxes are drawn as on the help card; Shift-Tab outdents any line](051-drawn-list-markers-and-outdent.md) | Feature | Accepted 2026-12-29 |
| 052 | [Claude agents work in a project-level sandbox](052-project-sandbox.md) | Process / Tooling | Accepted 2026-12-29 |
| 053 | [A mustache is Stache's mark](053-mustache-branding.md) | Feature / Design | Accepted 2026-12-29 |
