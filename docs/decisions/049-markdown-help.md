# 049: A markdown cheat sheet in the notes pane

- **Status:** Accepted 2026-12-15.
- **Area:** Feature

## Context
The notes editor styles markdown as you type (`MarkdownStyler`, decision 010), but the syntax isn't always at hand, and looking it up meant leaving Stache for a web page.

## Decision
- **A ? button next to the note's title, and ⌘/, toggle a cheat sheet card** over the top right of the note. It lists each piece of syntax with what it looks like, plus four tips (the other ways to write bold, italic and lists; lists continue on Return; Tab indents; checkboxes and links are clickable).
- **Built in, not a link.** A link would open a browser, which the drawer would hide behind, and a general markdown guide shows syntax Stache doesn't style (tables, images, footnotes). Stache also promises never to touch the network.
- **It lists exactly what the editor styles.** A test runs every example through `MarkdownStyler` and checks it gets the style the card shows, so the two can't drift apart.
- **A card in the drawer, not a popover or a window.** A popover is a separate window: the drawer closes when it loses key status.
- **Closing:** the button, ⌘/ again, the × on the card, or Esc. Esc closes the card first and the drawer on the next press. Closing the drawer closes the card too.
- The card scrolls when the drawer is too short to show it whole.

## Why
- Nearly free: one SwiftUI view, no new files on disk, and nothing runs until it's opened.

## Consequences
- When `MarkdownStyler` learns new syntax, add a row to `MarkdownHelp.hints`; the test only checks the rows that exist.
- The card covers the right part of the note while it's open.
