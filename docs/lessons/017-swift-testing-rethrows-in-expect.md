# 017: Swift Testing: rethrowing calls inside `#expect`

**What happened.** `#expect(!store.clips.contains(where: \.isImage))` failed to compile with *"call can throw, but it is not marked with 'try'"*, even though nothing throws.

**Why.** `contains(where:)` is `rethrows`. Inside the `#expect` macro's expansion, the compiler can't prove that the key-path closure doesn't throw.

**What to do.** Compute the value first (`let count = clips.filter(\.isImage).count`) and expect on the `let`. This is the same habit as lesson 005: store results before `#expect`.

**Also.** Adding images changed what "no text" means: v1's `skipsNonTextContent` test used `public.png` as its example of unsupported content. When a feature widens what's captured, check the old "skip" tests for examples that are now valid input.
