# 020: Clip store rules (order, caps, dedupe, persistence)

- **Status:** Accepted 2026-12-10 (M2). Dedupe and file cleanup for image clips: see 033.
- **Area:** Architecture

## Context
SPEC §5.1 and §5.3 set the limits (50 unpinned, pins don't count, at most 20 pins), dedupe by plain text, and debounced atomic JSON. A few details were left open.

## Decision
- **Order:** `ClipStore.clips` is newest first. Display order (`ordered`) is the pinned section first, then recent. ⌘1–⌘9 and ↑/↓ follow the display order of the (search-filtered) list.
- **Dedupe:** the existing clip moves to the top and only `createdAt` is refreshed (as in the spec). Its id, pin state, RTF and source app are kept.
- **Cap:** trimming happens only when a clip is **added**. Unpinning an old item never makes it disappear on the spot. The list can briefly hold 51 until the next copy.
- **Pins:** `togglePin` refuses a 21st pin (returns `false`). For M4: the UI shows no message for this yet.
- **Persistence:** `ClipFile` is an actor, so encoding and the atomic write happen off the main actor. Saves are debounced 1 s after the last change. On quit, a pending save is written synchronously (`applicationWillTerminate`), the one exception to "I/O off the main actor". Dates are ISO 8601, pretty-printed, so the file is easy to read.
- **Load:** async at launch. Clips captured before the load finished are kept and win on duplicate text. An undecodable file is renamed to `clips.corrupt.json` instead of being overwritten.
- **Search:** case-insensitive `range(of:options:.caseInsensitive)` over `plain`, in display order. Also matches the source app name: see 037.

## Why
These choices are predictable and never lose data silently.

## Consequences
"Clear history" and "Clear on quit" are Settings items (M4); the store has no clear API yet.
