import AppKit
import ImageIO
import SwiftUI

/// Small in-memory cache of image-clip thumbnails (decision 033). Thumbnails are decoded with
/// ImageIO off the main actor, only when a row appears, and the cache is size-limited so idle
/// memory stays inside the idle-memory budget (CLAUDE.md).
@MainActor
final class ClipThumbnailCache {
    static let shared = ClipThumbnailCache()

    private let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 12 * 1024 * 1024 // bytes of decoded pixels
        return cache
    }()

    func thumbnail(for url: URL, maxPixelSize: Int) async -> NSImage? {
        let key = "\(url.lastPathComponent)@\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let decoded = await Task.detached(priority: .userInitiated) {
            Self.decodeThumbnail(url, maxPixelSize: maxPixelSize)
        }.value
        guard let decoded else { return nil }
        let image = NSImage(cgImage: decoded, size: NSSize(width: decoded.width, height: decoded.height))
        cache.setObject(image, forKey: key, cost: decoded.width * decoded.height * 4)
        return image
    }

    nonisolated static func decodeThumbnail(_ url: URL, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// Pure sizing rules for image thumbnails (decision 035).
enum ThumbnailLayout {
    /// Box a thumbnail must fit in, in points: history rows, the Current card, and expanded.
    static let rowBox = CGSize(width: 240, height: 56)
    static let currentBox = CGSize(width: 360, height: 120)
    /// Expanded: as wide as the row allows, capped in height so the list stays usable.
    static let expandedBox = CGSize(width: CGFloat.infinity, height: 600)

    /// The largest size with the image's aspect ratio that fits in `box`, never larger than the
    /// image itself (one point per pixel), so small images are not blown up.
    static func fittedSize(pixelSize: CGSize, in box: CGSize) -> CGSize {
        guard pixelSize.width > 0, pixelSize.height > 0 else { return .zero }
        let scale = min(box.width / pixelSize.width, box.height / pixelSize.height, 1)
        return CGSize(width: pixelSize.width * scale, height: pixelSize.height * scale)
    }

    /// `kCGImageSourceThumbnailMaxPixelSize` for an image shown at `displayed` points. ImageIO
    /// applies the limit to the image's *longest* side, so it must come from the longest displayed
    /// side, not from the height. Rounded up to 32 px so small layout changes reuse the cache,
    /// and never above the image's own size (that is already full resolution).
    static func decodePixelSize(displayed: CGSize, displayScale: CGFloat, pixelSize: CGSize?) -> Int {
        let longest = max(displayed.width, displayed.height) * displayScale
        var pixels = Int((longest / 32).rounded(.up)) * 32
        if let pixelSize {
            pixels = min(pixels, Int(max(pixelSize.width, pixelSize.height)))
        }
        return max(pixels, 1)
    }
}

/// Aspect-fit image of an image clip, loaded lazily and decoded at the size it is shown at.
/// Small thumbnails go through the shared cache; an expanded image is held only by this view,
/// so its memory is freed when it collapses.
struct ClipThumbnail: View {
    let url: URL?
    /// The image's size in pixels, if known (from the clip), for layout before decoding.
    let pixelSize: CGSize?
    /// Box the image must fit in, in points.
    let box: CGSize
    var useCache = true

    @Environment(\.displayScale) private var displayScale
    @State private var image: NSImage?
    @State private var displayed: CGSize = .zero

    private struct Request: Equatable {
        let url: URL?
        let pixels: Int
        let useCache: Bool
    }

    var body: some View {
        let aspect = pixelSize.flatMap { $0.height > 0 ? $0.width / $0.height : nil } ?? 1.5
        let limit = pixelSize ?? CGSize(width: CGFloat.infinity, height: .infinity)
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(aspect, contentMode: .fit)
            } else {
                Rectangle()
                    .fill(.quaternary)
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
            }
        }
        .frame(maxWidth: min(box.width, limit.width), maxHeight: min(box.height, limit.height),
               alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator.opacity(0.5)))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { displayed = $0 }
        .task(id: request) {
            guard let url, displayed.width > 0, displayed.height > 0 else { return }
            let pixels = request.pixels
            if useCache {
                image = await ClipThumbnailCache.shared.thumbnail(for: url, maxPixelSize: pixels)
            } else {
                let decoded = await Task.detached(priority: .userInitiated) {
                    ClipThumbnailCache.decodeThumbnail(url, maxPixelSize: pixels)
                }.value
                guard !Task.isCancelled, let decoded else { return }
                image = NSImage(cgImage: decoded, size: NSSize(width: decoded.width, height: decoded.height))
            }
        }
    }

    private var request: Request {
        Request(
            url: url,
            pixels: ThumbnailLayout.decodePixelSize(displayed: displayed, displayScale: displayScale,
                                                    pixelSize: pixelSize),
            useCache: useCache
        )
    }
}
