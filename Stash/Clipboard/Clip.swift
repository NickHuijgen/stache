import Foundation

/// One clipboard history entry (SPEC §5.3).
struct Clip: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var plain: String
    var rtf: Data?
    var sourceAppBundleID: String?
    var createdAt: Date
    var pinned: Bool

    init(
        id: UUID = UUID(),
        plain: String,
        rtf: Data? = nil,
        sourceAppBundleID: String? = nil,
        createdAt: Date = Date(),
        pinned: Bool = false
    ) {
        self.id = id
        self.plain = plain
        self.rtf = rtf
        self.sourceAppBundleID = sourceAppBundleID
        self.createdAt = createdAt
        self.pinned = pinned
    }
}

extension Clip {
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
