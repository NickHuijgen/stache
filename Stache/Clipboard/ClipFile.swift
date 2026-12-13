import Foundation

/// JSON persistence for the clip history: one file, written atomically.
/// An actor so reads and writes happen off the main actor.
actor ClipFile {
    let url: URL

    init(url: URL) {
        self.url = url
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Stache", directoryHint: .isDirectory)
            .appending(path: "clips.json", directoryHint: .notDirectory)
    }

    /// Returns the stored clips, or `[]` if there is no file yet.
    /// A file that can't be decoded is moved aside (`clips.corrupt.json`) instead of being overwritten later.
    func load() -> [Clip] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        do {
            return try Self.decoder.decode([Clip].self, from: data)
        } catch {
            let backup = url.deletingPathExtension().appendingPathExtension("corrupt.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: url, to: backup)
            return []
        }
    }

    func save(_ clips: [Clip]) throws {
        try Self.write(clips, to: url)
    }

    /// Synchronous write, for app termination where no async work can finish.
    nonisolated static func write(_ clips: [Clip], to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try encoder.encode(clips)
        try data.write(to: url, options: .atomic)
    }

    private nonisolated static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private nonisolated static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
