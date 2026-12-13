# 035: Image thumbnails: bounded size, click to expand

- **Status:** Accepted 2026-12-13. Supersedes the image "UI" and "Thumbnails" parts of [033](033-clipboard-images.md).
- **Area:** Feature

## Context
A very wide image (a 3316×176 screenshot strip) showed as a blurry bar across the whole row. There were two causes. The thumbnail was limited only in height, so a wide image took the full row width. It was also decoded with `kCGImageSourceThumbnailMaxPixelSize` = 2 × 1.6 × the row height (179 px). ImageIO applies that limit to the image's **longest** side, so the strip was decoded at about 179×10 px and then stretched to about 1000 pt. The user also wants to see an image large and at full resolution.

## Decision
- **Bounded thumbnails:** a thumbnail fits inside a box: 240×56 pt in history rows and 360×120 pt in the Current card. It keeps its aspect ratio and is never shown larger than its own pixel size (one point per pixel).
- **Sharp decoding:** decode at the *longest displayed side* × the screen's backing scale, rounded up to 32 px so that small layout changes reuse the cache. The size never goes above the image's own size, which is already full resolution. The rules are pure functions in `ThumbnailLayout` and covered by tests.
- **Click copies and expands:** the user chose this. Clicking an image row copies it and makes it current, as before. It also expands it in place to the full width of the list, capped at 600 pt high and decoded at the displayed size, which is full resolution whenever the image fits. Clicking the expanded image (now in the Current card) shrinks it again. Only one image is expanded at a time. Clicking a text clip collapses it. Return and ⌘1–9 are unchanged.
- **Memory:** the expanded image is held only by its view, not by the shared 12 MB thumbnail cache, so collapsing it frees the memory.

## Why
Expanding inline keeps everything inside the drawer, with no extra window and no Quick Look panel to manage on top of a non-activating panel. Decoding at the displayed size gives the same sharpness as the full bitmap, but a 6000×4000 photo isn't held at about 96 MB.

## Consequences
- An expanded image wider than the list is scaled down to fit, so 1:1 pixel zoom isn't available. Quick Look could add that later.
- The expanded state lasts until another click, including while the drawer is closed (the view stays alive). Nothing is decoded while the drawer is hidden.
