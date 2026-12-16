# 026: A bare F-key global hot key didn't fire on macOS 27

## What happened
For the global shortcut (decision 050), F-keys were first allowed on their own. A small test program registered hot keys with `RegisterEventHotKey` and posted the key with `CGEvent.post(tap: .cghidEventTap)`; the process was allowed to post events (`CGPreflightPostEventAccess` true).
- **⌃⌥⇧⌘J fired** in an `.accessory` app, as Stache is.
- **A bare F19, and ⌃⌥F19, never fired.** Registration returned `noErr` both times.
- In a `.prohibited` app, nothing fired at all.

## Why
Not confirmed. Likely candidates:
- F-key events carry the secondary-Fn flag, which doesn't match the registered modifiers.
- Posted F-key events take another path than real ones.

## What to do
- Don't offer F-key shortcuts until they've been seen to work on a real keyboard. Stache refuses F-keys for its global shortcut (`Shortcut.check`).
- To test a hot key without a keyboard, register a letter combination in an `.accessory` app and post it as above. Use a scratch program, not the user's Stache.
