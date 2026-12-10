# 011: NSTextStorageDelegate under Swift 6 strict concurrency

**What happened.** The coordinator's `textStorage(_:didProcessEditing:range:changeInLength:)` was written as `nonisolated` with `MainActor.assumeIsolated { … }` inside (the pattern from lesson 005). It failed with *"sending 'textStorage' risks causing data races"*.

**Why.** `NSTextStorageDelegate` isn't main-actor isolated (text storage can be used on any thread), and `NSTextStorage` isn't `Sendable`. So the compiler won't let the non-Sendable parameter cross into a main-actor closure.

**What to do.** Declare the conformance as `@preconcurrency NSTextStorageDelegate` on the `@MainActor` coordinator and write the method as a normal main-actor method. A text view's storage is only edited on the main thread, and `@preconcurrency` turns the assumption into a runtime check.

Lesson 005's `assumeIsolated` pattern is still right for `NSEvent` monitor closures, where nothing non-Sendable needs to go in or come out.
