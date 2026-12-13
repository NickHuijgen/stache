# 001: Native Swift 6 with SwiftUI + AppKit

- **Status:** Accepted (spec §2)
- **Area:** Architecture

## Context
Stache must feel native and be as light as possible (SPEC §1, §7).

## Decision
Swift 6 with strict concurrency. SwiftUI for layout and settings; AppKit where SwiftUI falls short (`NSPanel`, `NSStatusItem`, `NSTextView`).

## Why
Native frameworks give the smallest bundle, the lowest memory use and system-standard behaviour (dark mode, accessibility). Strict concurrency catches threading bugs at compile time.

## Consequences
UI code is `@MainActor`. Pure helpers are `nonisolated` so they can be tested (see lesson 004).
