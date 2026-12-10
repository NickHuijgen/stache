# 003: No third-party dependencies

- **Status:** Accepted (spec §1)
- **Area:** Architecture

## Context
Lightweight goal; avoid supply-chain and update churn.

## Decision
Apple frameworks only. Ask before adding any package.

## Why
Keeps the bundle small (< 5 MB), the build reproducible and the code fully understood.

## Consequences
Markdown styling, persistence and gesture detection are hand-written.
