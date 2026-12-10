# 022: Clip list keyboard handling lives on the search field

- **Status:** Accepted 2026-12-10 (M2). Revisit when M3 lands.
- **Area:** Feature

## Context
SPEC §5.4 lists ↑/↓, Return/⌥-Return, ⌘1–⌘9, ⌘⌫ and ⌘P. Keys only reach a SwiftUI view that has focus. Clicking a row copies it and closes the drawer, so rows can't be "clicked to focus". The scratchpad (M3, built in parallel) will also want focus when the drawer opens.

## Decision
- All list shortcuts are handled by `.onKeyPress` on the search field, so focusing the search field (click, or Tab) is how you drive the list from the keyboard.
- ↑/↓ moves a selection highlight (the search text is untouched). Return copies the selection, or the first match if nothing is selected, so "type, Return" works.
- ⌘⌫ deletes a clip only when one is selected; otherwise the text field keeps its normal ⌘⌫ behaviour.
- **Nothing is auto-focused** when the drawer opens. Whether the search field or the scratchpad gets initial focus is decided when both panes exist (after M3).
- Pins, search and keyboard navigation are also listed under M4. They're built now because SPEC §5.4 describes them as part of the list; M4 only needs polish.

## Why
A single focus point for keyboard handling is simple, and the parallel scratchpad work stays unconstrained.

## Consequences
⌘1–⌘9 only work while the search field has focus. If that feels clumsy in use, M4 can add a drawer-level key monitor.
