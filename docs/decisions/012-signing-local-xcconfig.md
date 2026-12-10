# 012: Apple Development signing, team ID in a git-ignored xcconfig

- **Status:** Accepted 2026-12-10
- **Area:** Tooling

## Context
Privacy permissions are tied to the code signature. Ad-hoc builds lose them on every rebuild (SPEC §12). The Team ID shouldn't be in the repo.

## Decision
Automatic signing with a free Personal Team. `Configs/Base.xcconfig` does `#include? "Local.xcconfig"`; `Configs/Local.xcconfig` (git-ignored) sets `DEVELOPMENT_TEAM`. Hardened runtime on. `make install` copies the Release build to `/Applications`.

## Why
A stable signature and a fixed install path keep permissions and Launch at login working.

## Consequences
Each new machine needs a `Local.xcconfig` (see lesson 002). CI builds unsigned.
