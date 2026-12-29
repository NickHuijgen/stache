# 051: List bullets and checkboxes are drawn as on the help card; Shift-Tab outdents any line

- **Status:** Accepted 2026-12-29. Supersedes part of 010 (list markers and checkboxes are no longer shown as dimmed syntax) and the Shift-Tab rule of 028.
- **Area:** Feature

## Context
The markdown help card (decision 049) shows `- item` as `•  item` and `- [ ]` / `- [x]` as boxes, but the editor showed the typed characters, dimmed. Its tip says "Tab and ⇧Tab indent and outdent", but Shift-Tab only worked on list items: on any other line it did nothing, so a tab typed with Tab could not be taken back with Shift-Tab.

## Decision
- **Bullet markers (`-`, `*`, `+`) are drawn as a dot; `- [ ]` and `- [x]` as one box** (SF Symbols `square` / `checkmark.square`, the same as the card). Numbers (`1.`) are shown as typed, in the text colour. The file stays plain markdown: `MarkdownTheme` hides the characters (clear colour) and tags the marker with `.stacheMarker`; a custom TextKit 2 layout fragment (`MarkerLayoutFragment`) draws the marker over them. Only paragraphs with a marker get that fragment.
- The hidden `- [ ]` is kerned to the box's width, so the item's text starts right after the box, at the same place for `[ ]` and `[x]`.
- Clicking anywhere on the drawn box toggles it: every hidden character carries its offset to the `[`.
- **Shift-Tab removes one leading tab (or up to four spaces) from every line in the selection**, list or not. On a line with no indentation it does nothing (it never moves focus or types a tab). Tab is unchanged: it indents list items and inserts a tab elsewhere.

## Why
- The card and the editor should agree: what the card shows is what you get.
- Drawing over hidden text keeps the styler pure and the file untouched; replacing the text with attachments would change what is saved and copied.

## Consequences
- The cursor still steps through the hidden characters of a marker, as in other live-markdown editors.
- Styling a task line measures one short string (the hidden `- [ ]`); other lines cost nothing extra.
