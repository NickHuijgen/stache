# 053: A mustache is Stache's mark

- **Status:** Accepted 2026-12-29.
- **Area:** Feature / Design

## Context
Stache had no app icon (Finder and Login Items showed a blank one) and used a generic SF Symbol (`tray.and.arrow.down`) in the menu bar.

## Decision
- **One shape, `MustacheShape`** (`Stache/App/MustacheShape.swift`): a symmetric mustache with curled tips, drawn from Bézier curves.
- **Menu bar:** the shape drawn in code as a template image, so macOS tints it for light and dark menu bars. The item is a little wider than a square one (26 pt), because the shape is wide and flat. Paused capturing dims it (the outlined/filled tray pair is gone).
- **App icon:** the mustache in dark brown on a light cream rounded square, on Apple's icon grid. `make icon` draws all sizes into `AppIcon.appiconset` from the same shape (`scripts/icon/main.swift`) and writes `docs/images/icon.png` for the README. The PNGs are committed; the build doesn't draw them.

## Why
- Simple and recognisable at 16 px, and it is the app's name.
- Drawing from one path keeps the menu bar icon and the app icon identical, with no hand-made image files to keep in sync and no design tool.

## Consequences
- To change the mark, edit `MustacheShape` and run `make icon`.
- macOS 27 shows the icon with its own glass edge; it isn't put in a grey frame. Check with `NSWorkspace.icon(forFile:)` outside the sandbox (the sandbox blocks the icon service and returns a placeholder).
- The icon adds about 0.1 MB to the bundle.
