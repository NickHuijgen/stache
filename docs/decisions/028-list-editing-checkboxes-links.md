# 028: List editing, checkboxes and links

- **Status:** Accepted 2026-12-10 (M3)
- **Area:** Feature

## Context
SPEC §6.2: Return continues a list, Return on an empty item ends it, Tab/Shift-Tab indent list items; clicking a checkbox toggles it; ⌘-click opens a link.

## Decision
- **Return** (with the cursor after the item's marker): inserts a newline plus the same indent and marker. Numbered items get the next number; checkbox items continue as `- [ ] ` (unchecked). On an empty item, Return removes the marker and leaves an empty line. Inside a code block, Return is a plain newline.
- **Tab / Shift-Tab** on list lines (all list lines in the selection) indents by **one tab character** / removes one leading tab or up to four spaces. A tab counts as 4 columns in CommonMark, so it nests correctly under both `- ` and `1. ` parents. On non-list lines Tab inserts a tab as usual.
- **Checkbox click:** the `[ ]`/`[x]` range carries a custom attribute; clicking it flips the mark as an undoable edit without moving the cursor. The restyle then dims and strikes the item.
- **Links:** the link text carries a custom attribute with the URL, not `.link`, so a plain click places the cursor and only ⌘-click opens it (URLs with a scheme only).

## Why
This matches Bear and most markdown editors. A tab is unambiguous to outdent and valid for both list types. Custom attributes keep the click logic independent from the styling code.

## Consequences
Indented lists use tabs in the saved file. Relative links (no scheme) do nothing on ⌘-click.
