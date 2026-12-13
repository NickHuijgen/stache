# 033: Images in the clipboard history

- **Status:** Accepted 2026-12-10; thumbnail size and image click partly superseded by [035](035-image-thumbnail-size-and-expand.md). Supersedes SPEC §1 "images are a non-goal for v1" and §9 item 5; extends 008 and 020.
- **Area:** Feature / Architecture

## Context
The user wants copied images in the history. They chose: store images as files on disk, keep only thumbnails in memory, count images toward the 50-item cap, skip images over 20 MB, and make clicking an image copy it and make it current, without an editor.

## Decision
**Capture** (`ClipboardFilter`)
- Text wins: if the pasteboard has `.string` or RTF, it's captured as text, as before. Only content without text is considered as an image.
- `public.file-url` present: skipped (`.unsupported`). Finder copies put file icons on the pasteboard as images, and files are out of scope.
- Image types: `public.png` (preferred), then `public.tiff`. Screenshots, Preview, Safari and Chrome all provide one of these.
- Every skip rule (privacy markers, own writes, excluded apps, pause) runs on type identifiers **before** any image data is read. When images are disabled (no `ImageFileStore`), image data is never read.
- **Size:** `NSPasteboard` has no cheap size query, so the data is read once and dropped if it's over 20 MB (`.imageTooLarge`).

**Storage** (`ImageFileStore`, an actor, so all hashing, conversion and file I/O happens off the main actor)
- One PNG per clip in `~/Library/Application Support/Stache/images/<uuid>.png`. PNG data is written as is; TIFF and anything else is converted to PNG with ImageIO.
- `Clip` gains only **optional** fields (`imageFile`, `imageWidth`, `imageHeight`, `imageHash`), so v1 `clips.json` files still decode (tested). Image clips have empty `plain`.
- **Dedupe:** SHA-256 of the copied bytes (CryptoKit). The same image again moves to the top and becomes current, like text. A generic `dedupeKey` (`image:<hash>` or `text:<plain>`) replaces plain-text comparison when merging on load.
- **Files follow clips:** delete, clear history (pins kept) and trimming remove the image files, serialised in a background task. On load, clips whose file is missing are dropped, and files no clip refers to are removed. Files younger than 60 s are spared, so an image being captured at launch isn't deleted.
- Images count toward the 50 unpinned items, like any clip.

**Current clip:** a copied image becomes current once its file is stored, but only if nothing else was copied meanwhile (`changeCount` check). Until then, nothing is current.

**Writing back** (`ClipboardWriter`): the stored PNG plus the internal marker. **PNG only, no TIFF.** Every current macOS app reads PNG, and an eager TIFF of a large screenshot would mean tens of MB of uncompressed pixels on every click. Lazy TIFF via `NSPasteboardItemDataProvider` is possible later if an app turns out to need it.

**UI**
- Image rows show a rounded, aspect-fit thumbnail (56 pt high), "Image · 1280×720" and the age. Pin and delete work as for text.
- The Current card shows a 140 pt preview.
- **Click:** copy + make current, no editor. Any running text edit is finished first, so its pending text can't overwrite the image.
- **Return / ⌘1–9:** copy and close, as for text.
- **Search:** text-only, so images show only when the search is empty.

**Thumbnails** (`ClipThumbnailCache`): decoded with `CGImageSourceCreateThumbnailAtIndex` (about 2× display size) in a detached task when a row appears. Kept in an `NSCache` limited to 12 MB of decoded pixels. Nothing is decoded while the drawer stays closed.

## Why
Files instead of JSON blobs keep `clips.json` small and launch fast. Thumbnails and a bounded cache keep idle memory inside the SPEC §7 budget. Reading types before data keeps password managers and excluded apps private, even for images.

## Consequences
- **Disk:** up to 50 unpinned plus 20 pinned images on disk, worst case 70 × 20 MB (realistically a few MB each).
- **Copy-back:** an app that only accepts TIFF won't paste a copied-back image (none known).
- **Not captured:** a copy with both text and an image (e.g. some rich documents) is stored as text only.
