# 043: Drawer opacity: a tint over the frosted material, as a setting

- **Status:** Accepted 2026-12-14. Adds a row to the settings in 030.
- **Area:** Feature

## Context
The drawer's background is `NSVisualEffectView` with the `.popover` material, blending what's behind the window. Each part of the drawer takes on a different tint, depending on the window underneath it. The user noticed identical section headers ("Pinned" in the clipboard and in the notes list) looking like different fonts, because one sat on a near-white patch and the other on grey. They asked for a slightly more opaque drawer, as a setting.

## Decision
- **The tint:** `DrawerView` draws the system window background colour over the material, at the **Opacity** setting's strength.
  - It's shaped like the sheet, with rounded bottom corners.
  - It follows light/dark mode, because it is `windowBackgroundColor`.
- **The setting:** Settings → General → Drawer → **Opacity**.
  - It's a slider from **0% to 80%** in 5% steps, **default 35%**, stored as `drawerOpacity` and clamped like the other settings.
  - 0% is the original fully frosted look. The range stops at 80%, so a hint of the frosted glass always remains.
  - It applies live while the drawer is open.
- **The README screenshot** is taken at the default (decision 040).

## Why
- **A tint on top keeps the native material** (vibrancy, blur) and only evens out the colour. Swapping in an opaque colour would lose the frosted look altogether.
- **A setting,** because how much see-through looks good depends on the wallpaper and on taste.

## Consequences
At higher opacity, secondary text gets slightly less vibrancy from the material behind it. That's the price of a uniform look.
