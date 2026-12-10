# 009: Choosing a clip copies it; the user presses ⌘V

- **Status:** Accepted (spec §5.4)
- **Area:** Feature

## Context
Auto-paste needs synthetic key events, which require Accessibility permission.

## Decision
Click/Return writes the clip to the pasteboard and closes the drawer; ⌥ copies it as plain text only. Auto-paste is a later opt-in (SPEC §9).

## Why
No scary permissions in v1.

## Consequences
One extra keystroke for the user.
