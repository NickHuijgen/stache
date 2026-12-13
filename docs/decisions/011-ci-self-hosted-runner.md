# 011: CI runs on a self-hosted runner on the dev Mac

- **Status:** Accepted 2026-12-10
- **Area:** Tooling

## Context
GitHub-hosted macOS arm64 runners never picked up the job (capacity), and might lack the macOS 27 SDK. Hosted macOS minutes are expensive on private repos.

## Decision
GitHub Actions with `runs-on: [self-hosted, macOS, ARM64, stache-mac]`. The runner lives in `~/actions-runner-stache` and is started on demand with `run.sh`. The workflow uses `DEVELOPER_DIR` (no sudo) and `CODE_SIGNING_ALLOWED=NO`.

## Why
Starts immediately, uses the same Xcode/SDK as local builds and costs nothing.

## Consequences
PR checks only run while the runner is started. Details and recovery steps are in lesson 003.
