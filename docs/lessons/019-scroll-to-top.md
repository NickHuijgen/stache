# 019: Scrolling a SwiftUI list to the top: use `ScrollPosition`, not a marker view

## What happened
To scroll the clip list to the top when the current clip changes, we put a zero-height `Color.clear` with an id at the top of the `LazyVStack` and called `ScrollViewReader`'s `proxy.scrollTo(id, anchor: .top)`. The handler ran, but the list didn't move.

## Why
`scrollTo(id:)` needs its target to be laid out with a size. A zero-height view inside a lazy stack can be ignored, so the call silently does nothing.

## What to do
To scroll to an edge, use `@State var position = ScrollPosition(edge: .top)` with `.scrollPosition($position)` and call `position.scrollTo(edge: .top)`. It needs no target view. Keep `proxy.scrollTo(id)` for scrolling to real rows, such as the keyboard selection.
