import Foundation

/// One clipboard history entry (SPEC §5.3): text, or an image (decision 033).
///
/// Image fields are optional so history files written before images existed still decode.
struct Clip: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    /// Text content. Empty for image clips.
    var plain: String
    var rtf: Data?
    var sourceAppBundleID: String?
    var createdAt: Date
    var pinned: Bool
    /// File name of the stored PNG inside the images folder (image clips only).
    var imageFile: String?
    var imageWidth: Int?
    var imageHeight: Int?
    /// SHA-256 of the copied image data, for dedupe.
    var imageHash: String?

    init(
        id: UUID = UUID(),
        plain: String,
        rtf: Data? = nil,
        sourceAppBundleID: String? = nil,
        createdAt: Date = Date(),
        pinned: Bool = false,
        imageFile: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        imageHash: String? = nil
    ) {
        self.id = id
        self.plain = plain
        self.rtf = rtf
        self.sourceAppBundleID = sourceAppBundleID
        self.createdAt = createdAt
        self.pinned = pinned
        self.imageFile = imageFile
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.imageHash = imageHash
    }
}

extension Clip {
    var isImage: Bool { imageFile != nil }

    /// What makes two clips "the same" for dedupe: the image content, or the plain text.
    var dedupeKey: String {
        if let imageHash { return "image:" + imageHash }
        return "text:" + plain
    }

    /// "1280×720", or nil for text.
    /// Pixel size of an image clip, for laying out its thumbnail before it is decoded.
    var imagePixelSize: CGSize? {
        guard let imageWidth, let imageHeight else { return nil }
        return CGSize(width: imageWidth, height: imageHeight)
    }

    var imageSizeText: String? {
        guard let imageWidth, let imageHeight else { return nil }
        return "\(imageWidth)×\(imageHeight)"
    }

    /// Cheap heuristic for showing a row in a monospaced font.
    var looksLikeCode: Bool { Self.looksLikeCode(plain) }

    static func looksLikeCode(_ text: String) -> Bool {
        let sample = text.prefix(2_000)
        var score = 0
        let markers = [
            "{", "}", "();", "=>", "->", "</", "/>", "==", "!=", "&&", "||", "::",
            "#include", "import ", "func ", "def ", "const ", "return ",
        ]
        for marker in markers where sample.contains(marker) {
            score += 1
        }
        let lines = sample.split(separator: "\n", omittingEmptySubsequences: true)
        if lines.count > 1 {
            let indented = lines.filter { $0.hasPrefix("    ") || $0.hasPrefix("\t") }.count
            if indented * 3 >= lines.count { score += 2 }
            let codeEndings = lines.filter { $0.hasSuffix(";") || $0.hasSuffix("{") }.count
            if codeEndings * 3 >= lines.count { score += 2 }
        }
        if sample.hasPrefix("$ ") || sample.hasPrefix("#!/") { score += 2 }
        return score >= 2
    }
}
