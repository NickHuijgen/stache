# 004: Swift 6: main-actor constants as default arguments

**What happened.** In `DrawerController` (which is `@MainActor`), a `nonisolated static func drawerFrame(…)` used `maxWidth: CGFloat = maxWidth` as a default argument. Under Swift 6 strict concurrency the build failed with *"main actor-isolated default value in a nonisolated context"*.

**Why.** In a `@MainActor` type, static constants are main-actor isolated too, so a nonisolated function can't read them, not even as a default argument.

**What to do.** Mark constants that are just plain values `nonisolated static let`. Keep layout and logic helpers `nonisolated` and pure, so you can unit-test them without the main actor (as CLAUDE.md asks).

**Tip.** You can typecheck quickly without Xcode or the project:
```
swiftc -typecheck -parse-as-library -swift-version 6 -target arm64-apple-macos27.0 Stache/**/*.swift
```
