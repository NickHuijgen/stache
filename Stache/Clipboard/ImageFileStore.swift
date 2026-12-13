import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Image clips on disk (decision 033): one PNG per clip in `directory`, next to clips.json.
/// An actor, so hashing, converting and file I/O happen off the main actor.
actor ImageFileStore {
    /// Copies bigger than this are not stored.
    nonisolated static let maxImageBytes = 20 * 1024 * 1024

    nonisolated let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    nonisolated static var defaultDirectory: URL {
        URL.applicationSupportDirectory
            .appending(path: "Stache", directoryHint: .isDirectory)
            .appending(path: "images", directoryHint: .isDirectory)
    }

    nonisolated func url(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    struct StoredImage: Sendable, Equatable {
        let fileName: String
        let width: Int
        let height: Int
    }

    nonisolated static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    func hash(of data: Data) -> String {
        Self.hash(data)
    }

    /// Writes the image as PNG (PNG data as is, anything else converted).
    /// Returns `nil` when the data isn't a readable image.
    func store(_ data: Data) throws -> StoredImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }

        let png: Data
        if (CGImageSourceGetType(source) as String?) == UTType.png.identifier {
            png = data
        } else {
            guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            let output = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(
                output, UTType.png.identifier as CFString, 1, nil
            ) else { return nil }
            CGImageDestinationAddImage(destination, image, nil)
            guard CGImageDestinationFinalize(destination) else { return nil }
            png = output as Data
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileName = UUID().uuidString + ".png"
        try png.write(to: url(for: fileName), options: .atomic)
        return StoredImage(fileName: fileName, width: width, height: height)
    }

    func delete(_ fileNames: [String]) {
        for name in fileNames {
            try? FileManager.default.removeItem(at: url(for: name))
        }
    }

    /// Which of these files still exist (a file may have been removed by hand).
    func existing(_ fileNames: Set<String>) -> Set<String> {
        fileNames.filter { FileManager.default.fileExists(atPath: url(for: $0).path(percentEncoded: false)) }
    }

    /// Removes image files no clip refers to (left over from a crash or a cleared history).
    /// Files younger than `minimumAge` are kept: an image being captured right now is written
    /// before its clip is added.
    func removeOrphans(keeping referenced: Set<String>, minimumAge: TimeInterval = 60) {
        guard let names = try? FileManager.default.contentsOfDirectory(
            atPath: directory.path(percentEncoded: false)
        ) else { return }
        for name in names where !referenced.contains(name) {
            let fileURL = url(for: name)
            let modified = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            guard Date().timeIntervalSince(modified) >= minimumAge else { continue }
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    /// The stored PNG, for copying a clip back. Synchronous: only used on an explicit click.
    nonisolated func readPNG(_ fileName: String) -> Data? {
        try? Data(contentsOf: url(for: fileName))
    }
}
