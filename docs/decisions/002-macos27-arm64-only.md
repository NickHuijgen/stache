# 002: Target macOS 27 and Apple Silicon only

- **Status:** Accepted (spec §2)
- **Area:** Platform

## Context
This is a personal app that runs on one Mac.

## Decision
Deployment target macOS 27.0 and `ARCHS = arm64`. No availability checks or backwards-compatibility code.

## Why
Supporting only one OS and one architecture keeps the code simple and lets us use the newest APIs (e.g. `NSPasteboard.accessBehavior`).

## Consequences
Hosted CI runners might not have the 27 SDK; this is one reason CI runs on our own Mac (decision 011).
