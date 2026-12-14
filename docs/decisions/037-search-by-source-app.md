# 037: Clipboard search also matches the source app's name

- **Status:** Accepted 2026-12-14. Refines the search rule in 020.
- **Area:** Feature

## Context
Search only looked at a clip's plain text, so you couldn't find "the thing I copied in Safari", and image clips could never be found by search at all. Every clip already stores `sourceAppBundleID`.

## Decision
- A clip matches when the query is a case-insensitive substring of its plain text **or** of its source app's display name ("Safari", "Visual Studio Code").
- The display name comes from Launch Services (`NSWorkspace.urlForApplication` + `FileManager.displayName`, minus `.app`) and is cached per bundle ID in `AppNames`. The lookup is injected into `ClipStore` so tests don't touch Launch Services.
- The bundle ID itself is **not** searched: "com" or "apple" would match nearly everything.
- Clips from apps that are no longer installed only match by text.
- Order is unchanged: display order (pinned, then recent).

## Why
The app is often what you remember about a clip. Matching it in the same field keeps the UI unchanged and costs one cached dictionary lookup per clip per keystroke (≤70 clips).

## Consequences
Short queries match more clips than before (typing "e" matches everything copied in Safari). Image clips can now be found by their app.
