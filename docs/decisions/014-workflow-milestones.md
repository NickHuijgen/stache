# 014: Workflow: one milestone per branch and PR; docs for lessons and decisions

- **Status:** Accepted 2026-12-10
- **Area:** Process

## Context
We want work that's easy to follow and a record that survives between sessions.

## Decision
One SPEC §11 milestone per branch and PR, never committed directly to `main` (the only exception was the initial docs commit). Private repo `NickHuijgen/stache`. Lessons go in `docs/lessons/`, decisions in `docs/decisions/`, each with an index. Independent milestones (M2, M3) may be built in parallel in separate git worktrees.

## Why
Small PRs are easy to review, and the docs mean we don't have to work things out again later.

## Consequences
Every PR that makes or changes a decision adds or updates a decision file.
