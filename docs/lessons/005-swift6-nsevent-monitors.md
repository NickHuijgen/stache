# 005: Swift 6: NSEvent monitors and Swift Testing gotchas

**What happened.** Two compile errors while building M1:
1. A local event monitor written as `{ event in MainActor.assumeIsolated { …; return event } }` failed with *"conformance of 'NSEvent' to 'Sendable' is unavailable"*.
2. `#expect(d.handle(...))` on a `var` struct failed with *"cannot use mutating member on immutable value: '$0' is immutable"*.

**Why.**
1. `MainActor.assumeIsolated` returns its result across an isolation boundary, so the result must be `Sendable`, and `NSEvent` isn't.
2. The `#expect` macro captures its expression in a closure, where the value is immutable.

**What to do.**
1. Return only a `Bool` (or `Void`) from the isolated block and choose the event outside it:
   ```swift
   let consumed = MainActor.assumeIsolated { () -> Bool in … }
   return consumed ? nil : event
   ```
   Returning `Void` (the global monitors, the scroll monitor) is fine.
2. Store the result first: `let fired = d.handle(...); #expect(fired)`.
