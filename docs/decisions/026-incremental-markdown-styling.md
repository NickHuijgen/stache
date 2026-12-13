# 026: Incremental markdown styling with a stored fence state

- **Status:** Accepted 2026-12-10 (M3)
- **Area:** Architecture

## Context
SPEC §6.2: re-style only the paragraphs touched by an edit, never the whole document per keystroke. Fenced code blocks break pure line-by-line styling: whether a line is code depends on every ``` above it.

## Decision
- `MarkdownStyler` is pure: `styleLine(_:fence:)` returns `[Span]` (UTF-16 ranges + style) for one line. `MarkdownTheme` maps spans to fonts and colours; `MarkdownTextView` applies them from `NSTextStorageDelegate.textStorage(_:didProcessEditing:…)` (attributes only, as the API allows).
- Each paragraph stores its `FenceKind` (`none / open / inside / close`) as a custom text attribute (`app.stache.fence`). Attributes move with the text, so no separate line index has to be kept in sync.
- `restylePlan(_:edited:)` starts at the first edited paragraph, takes the fence state from the paragraph before it, styles every paragraph the edit touched, then continues **only while** the next paragraph's stored state disagrees with the newly computed one.
- Inline parsing masks escapes, code spans and link syntax before matching emphasis, so `*` inside `` `code` `` or a URL never italicises.
- Markdown syntax characters stay visible, dimmed with `secondaryLabelColor` (hiding them is a later option, SPEC §8).

## Why
Normal typing re-styles exactly one line (tested at 5,000 lines: one paragraph, well under 5 ms). Opening or closing a fence re-styles only up to where the state agrees again (to the end of the document for an unclosed fence, which is unavoidable). Pure functions are unit-tested without AppKit.

## Consequences
Emphasis matching is regex-based and line-local: a few CommonMark corner cases (e.g. `***both***`, emphasis spanning lines, link text containing `]`) render differently from a full parser. Only `#`–`###` are headings, per the spec. Link text is not parsed for nested emphasis.
