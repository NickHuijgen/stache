import Foundation

/// Text the `stache` command asks the app to put on the clipboard (decision 046).
/// One UTF-8 `.txt` file per request in `Inbox/Clipboard/`. The app writes the clipboard and then
/// removes the file; the command waits for that, so the command itself never needs the pasteboard.
enum ClipboardRequest {
    /// How long the command waits for Stache before writing the clipboard itself.
    static let wait: TimeInterval = 1
    /// Older requests are left over from a command that gave up or crashed: the app discards them,
    /// so a late start can't replace what is on the clipboard now.
    static let maxAge: TimeInterval = 5

    /// Writes the request atomically, inside `directory` only, and returns its file.
    static func submit(_ text: String, to directory: URL, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: StachePaths.requestName(at: now, extension: "txt"), directoryHint: .notDirectory)
        try StachePaths.writeRequest(Data(text.utf8), to: url)
        return url
    }

    /// Waiting request files, oldest first.
    static func pending(in directory: URL) -> [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return urls.filter { $0.pathExtension == "txt" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// The request to apply: the newest one made in the last `maxAge` seconds. Only the last copy
    /// would stay on the clipboard anyway.
    static func toApply(_ pending: [URL], now: Date) -> URL? {
        pending.last { url in
            guard let date = StachePaths.requestDate(of: url) else { return false }
            return now.timeIntervalSince(date) <= maxAge
        }
    }
}
