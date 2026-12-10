# 010: `.none` in an array of optionals means `nil`

**What happened.** A test compared stored fence kinds with `#expect(kinds == [.none, .open, .inside, .close, .none])`, where `kinds` was `[FenceKind?]`. It failed although every value was right. The failure output showed the expected array as `[nil, .open, .inside, .close, nil]`.

**Why.** In an optional context, `.none` resolves to `Optional.none` (nil), not to our enum's `none` case. Swift only warns about this in some positions.

**What to do.**
- Avoid naming an enum case `none` when it will appear in optionals, or always spell it out: `MarkdownStyler.FenceKind.none`.
- In tests, unwrap first (`compactMap`) and give the array literal an explicit type on its first element.
