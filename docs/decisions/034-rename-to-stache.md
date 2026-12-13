# 034: Rename the app to Stache

- **Status:** Accepted 2026-12-13
- **Area:** Product / Tooling
- **Supersedes:** the bundle IDs in [013](013-bundle-ids-and-tests.md)

## Context
"Stash" is a generic word. "Stache" (as in mustache) sounds the same, so it still says what the app does, but it has more personality.

## Decision
Rename everything to Stache: targets, scheme and folders (`Stache`, `StacheTests`), the display name, Swift names (`StacheApp`, `StacheTextView`, `.stacheInternal`, `.stacheFence`, ...), docs, the GitHub repo (`NickHuijgen/stache`) and the CI runner (`~/actions-runner-stache`, label `stache-mac`).

- Bundle ID `app.stache.Stache` (tests: `app.stache.StacheTests`).
- Private pasteboard marker type `app.stache.internal`.
- Data folder `~/Library/Application Support/Stache/`.

No migration code: the app had a single user, whose data was moved by hand (folder `mv` plus `defaults export app.stash.Stash` / `defaults import app.stache.Stache`).

## Why
A full rename keeps internal names in line with the product name. Migration code would stay in the app forever to serve one install.

## Consequences
macOS treats Stache as a new app: pasteboard access ("Always Allow") and launch at login must be granted again. Old `app.stash.*` identifiers no longer mean anything to the app.
