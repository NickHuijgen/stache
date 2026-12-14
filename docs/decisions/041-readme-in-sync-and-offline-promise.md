# 041: The README stays in sync, and it promises Stache is offline

- **Status:** Accepted 2026-12-14
- **Area:** Process / Privacy

## Context
Now that the repo is public, the README is how people learn what Stache does. A README that no longer matches the app misleads them, and most changes are made by agents who won't update it unless told to.

The user also wants the README to say Stache is lightweight and never connects to the internet. That matches the spec: §1 says no dependencies, §7 says no networking and no network entitlement.

## Decision
- **The README has a "Lightweight and private" section** that makes the claims explicit:
  - no networking code;
  - it reads the clipboard only with permission and only when it changed;
  - excluded apps and items marked confidential are skipped;
  - measured size, memory, CPU and open latency.

  It also says plainly what Stache does **not** protect: the data isn't encrypted by Stache, the app isn't sandboxed, and Claude Code is an online service.
- **CLAUDE.md workflow rule:** a PR that changes anything the README describes updates the README in the same PR. If the performance numbers could change, re-measure them as in lesson 014.
- **The offline promise is a hard rule:** no networking code, network entitlement or dependency that phones home. A feature that seems to need one goes to the user first.

## Why
- **The privacy claims have to be true,** so they're stated precisely, with a way to check them, and with their limits.
- **Putting the README rule next to the screenshot rule** (decision 040) means agents meet both at the same moment, while preparing a PR.

## Consequences
- Every PR gets a README check.
- Any future online feature (sync, update checks, an online integration) first needs a decision that supersedes this one, and a README change.
