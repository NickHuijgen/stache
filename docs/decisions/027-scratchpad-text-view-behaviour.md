# 027: Scratchpad text view: shortcuts, plain text, substitutions, focus

- **Status:** Accepted 2026-12-10 (M3)
- **Area:** Feature

## Context
The drawer is a non-activating panel in an agent app (no visible menu bar of our own, and Stache usually isn't the active app while you type). The spec wants undo/redo, system spell check, ⌘F Find, and copying plain markdown.

## Decision
- **Shortcuts handled by the text view itself** (`StacheTextView.performKeyEquivalent`, only while it is first responder): ⌘Z / ⇧⌘Z, ⌘X / ⌘C / ⌘V / ⌘A, ⌘F (find bar), ⌘G / ⇧⌘G, ⌘E. We don't rely on main-menu key equivalents reaching a panel of an inactive app.
- **Plain text mode** (`isRichText = false`): copy writes only the markdown string; paste inserts plain text. Styling is display-only attributes.
- **Spelling follows the system**: continuous spell check on; auto-correct and text replacement follow `NSSpellChecker`'s system settings. **Smart quotes, smart dashes, link and data detection are off**, because they would corrupt markdown (`--`, `` ` ``, `"` in code).
- **Focus:** when the drawer becomes key and nothing in it has focus yet, the scratchpad takes focus, so you can type immediately. If something else had focus (e.g. the clipboard search field in M2), focus is left alone, so state is preserved between openings.
- **Esc** is consumed by the drawer's local key monitor before it reaches the text view, so it always closes the drawer (and never triggers NSTextView's completion popup).

## Why
Explicit handling works regardless of activation state and doesn't depend on a SwiftUI-generated main menu. Turning off substitutions is the usual choice for markdown/code editors.

## Consequences
New shortcuts must be added to `performKeyEquivalent` as well. If the system "Correct spelling automatically" setting changes while Stache runs, it applies after a restart.
