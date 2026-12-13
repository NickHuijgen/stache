# 008: Clipboard: poll changeCount, store as one JSON file

- **Status:** Accepted (spec §5), M2. Text-only capture extended to images by 033.
- **Area:** Architecture

## Context
macOS has no pasteboard-change notification. History is small (50 + 20 pinned text items).

## Decision
Poll `NSPasteboard.general.changeCount` every 0.5 s (tolerance 0.25 s) and read contents only when it changes. Persist to `~/Library/Application Support/Stache/clips.json`, written atomically and debounced (~1 s). Text only (`.rtf` + `.string`). Skip concealed/transient/auto-generated types, excluded apps, our own writes (`app.stache.internal`) and whitespace. Deduplicate by moving the existing item to the top.

## Why
Polling costs almost no CPU. A few hundred KB of JSON is simpler than SQLite or SwiftData and easy to inspect.

## Consequences
Pasteboard access sits behind a `PasteboardReading` protocol so filtering and dedupe can be tested. The privacy onboarding card appears when `accessBehavior` is not "always allow".
