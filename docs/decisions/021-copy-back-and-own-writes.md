# 021: Copy-back and skipping Stache's own writes

- **Status:** Click behaviour changed by 032 (click now edits; Return / ⌘1–9 still copy and close).
- **Original status:** Accepted 2026-12-10 (M2)
- **Area:** Feature

## Context
SPEC §5.4: click/Return writes the clip back (RTF + string + private marker) and closes the drawer; ⌥ copies plain text only. SPEC §5.1: Stache's own writes must not be stored.

## Decision
- `ClipboardWriter.copy` declares `[.rtf?, .string, app.stache.internal]`. With ⌥ (plain only) the RTF is left out. The marker gets empty data.
- Two layers keep our own write out of the history: the monitor calls `ignoreCurrentChange()` right after writing (so it doesn't even read the types), and the filter skips any item carrying `app.stache.internal`, which also covers a change it might otherwise see.
- Copying a clip does **not** move it to the top (it's our own write, so the spec says skip it).
- Drawer content closes the drawer through the `\.closeDrawer` environment value (`CloseDrawerAction`), which `DrawerController(content:)` injects. Content views don't need a reference to the controller.

## Why
Following the spec exactly keeps behaviour predictable. The environment action is the smallest coupling between the drawer and its panes, and M3 can use it too.

## Consequences
Other clipboard managers that honour nspasteboard.org won't know our marker type and will record Stache's copy-back. That's fine.
