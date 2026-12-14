# 044: Collapsing the notes list animates, and the rail shows the notes

- **Status:** Accepted 2026-12-14. Refines the collapsed state in 036.
- **Area:** Feature

## Context
- **No animation:** collapsing the notes list (decision 036) swapped the sidebar for a 38 pt rail with SwiftUI transitions inside `withAnimation`. The setting lives in UserDefaults (`@AppStorage`), also changed by ⌥⌘S, and that transaction doesn't reliably reach the change. In practice it didn't animate.
- **Empty rail:** below its two buttons, the rail was empty space.

## Decision
- **Animation:**
  - The sidebar and the rail both stay in the view tree, layered in one column.
  - The column's width animates between 210 and 38 pt (ease-in-out, 0.2 s) while the two cross-fade. Clipping hides the sidebar's overflow.
  - The animation is attached to the value (`.animation(_:value: collapsed)`) on the whole row, so it runs however the setting changes, and the editor's edge slides along.
  - The sidebar keeps its state, such as the search text, while collapsed.
- **Rail content:** under the toggle and New Note buttons, every note is a 26 pt tile with its title's first letter or emoji, "·" if untitled.
  - Pinned notes come first, then a short divider, then the rest.
  - The open note uses the selected highlight, and new notes show the accent dot.
  - Hovering shows the full title; clicking opens the note and moves the cursor into it.
  - The tiles scroll when there are many notes.

## Why
- **Animating the width** is a real collapse: the editor visibly gains the space. Before, the panel just swapped.
- **Initials are the least information** that still lets you switch notes without expanding the list. The highlight and the dot keep the state visible.

## Consequences
- **Notes with the same first letter look alike** in the rail. The tooltip and the order tell them apart.
- **Sidebar rows stay in memory while collapsed.** They're cheap (a few views per note).
