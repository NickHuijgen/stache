# 013: Bundle IDs and test framework

- **Status:** Accepted 2026-12-10; bundle IDs superseded by [034](034-rename-to-stache.md)
- **Area:** Tooling

## Context
We needed identifiers and a test style before writing the first test.

## Decision
Bundle ID `app.stash.Stash` (tests: `app.stash.StashTests`); the private pasteboard marker type is `app.stash.internal`. Tests use **Swift Testing** (`import Testing`, `@Test`, `#expect`), hosted in the app.

## Why
Swift Testing is the current Apple standard and gives clearer failure output.

## Consequences
Renaming the app later means changing the bundle ID, which resets granted permissions.
