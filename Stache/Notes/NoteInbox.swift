import Foundation

/// Requests from the `stache` command waiting in the inbox folder (decision 038).
/// Only the app applies them, so only the app ever writes notes and `index.json`.
actor NoteInbox {
    nonisolated let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    /// Waiting requests, oldest first. A file that can't be decoded comes back with a nil request.
    func pending() -> [(url: URL, request: NoteRequest?)] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { return [] }
        return urls
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let request = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(NoteRequest.self, from: $0) }
                return (url, request)
            }
    }

    func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

/// Calls `onChange` when files are added to, removed from or renamed in a folder.
/// One kernel event source; costs nothing while the folder is quiet.
final class FolderWatcher: Sendable {
    private let source: DispatchSourceFileSystemObject

    init?(directory: URL, onChange: @escaping @Sendable () -> Void) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fd = open(directory.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write], queue: DispatchQueue(label: "app.stache.inbox", qos: .utility))
        source.setEventHandler(handler: onChange)
        source.setCancelHandler { close(fd) }
        source.resume()
    }

    deinit {
        source.cancel()
    }
}
