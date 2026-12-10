# 010: Scratchpad: NSTextView (TextKit 2) with a hand-written incremental markdown styler

- **Status:** Accepted (spec §6), M3
- **Area:** Architecture

## Context
Bear-style live markdown needs per-range attributes; SwiftUI `TextEditor` can't do that cleanly. Typing must stay smooth in a 5,000-line document.

## Decision
`NSTextView` (TextKit 2) wrapped in `NSViewRepresentable`. A line-based `MarkdownStyler` written as pure functions that return attribute ranges; it re-styles only the paragraphs an edit touched, from the `NSTextStorageDelegate`. Source of truth is the plain file `scratchpad.md`, autosaved after typing stops (debounced) and reloaded when it changes on disk.

## Why
Incremental styling means each keystroke costs the same no matter how long the document is. Pure functions are easy to unit-test.

## Consequences
Syntax characters stay visible but dimmed in v1.
