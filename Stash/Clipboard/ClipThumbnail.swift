import AppKit
import ImageIO
import SwiftUI

/// Small in-memory cache of image-clip thumbnails (decision 033). Thumbnails are decoded with
/// ImageIO off the main actor, only when a row appears, and the cache is size-limited so idle
/// memory stays inside the SPEC §7 budget.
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

/// Aspect-fit thumbnail of an image clip, loaded lazily.
struct ClipThumbnail: View {
    let url: URL?
    let height: CGFloat

    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.quaternary)
                    .frame(width: height * 1.5)
                    .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
            }
        }
        .frame(maxHeight: height, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator.opacity(0.5)))
        .task(id: url) {
            guard let url else { return }
            // 2× the display height for Retina screens.
            image = await ClipThumbnailCache.shared.thumbnail(for: url, maxPixelSize: Int(height * 2 * 1.6))
        }
    }
}
