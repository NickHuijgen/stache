import AppKit

/// Puts text from `stache copy` on the clipboard (decision 046). The command drops the text in
/// `Inbox/Clipboard/` instead of writing the pasteboard itself, so it also works inside Claude
/// Code's sandbox, which can allow a folder but blocks the pasteboard.
@MainActor
final class ClipboardInbox {
    let directory: URL
    private let write: @MainActor (String) -> Void
    private var watcher: FolderWatcher?

    init(
        directory: URL = StachePaths.clipboardInbox,
        write: @escaping @MainActor (String) -> Void = ClipboardInbox.writeToPasteboard
    ) {
        self.directory = directory
        self.write = write
    }

    /// Discards stale requests, then applies each new one as it arrives. One kernel event source.
    func start() {
        watcher = FolderWatcher(directory: directory) { [weak self] in
            Task { @MainActor [weak self] in self?.process() }
        }
        process()
    }

    /// Writes the newest recent request and removes them all. The file goes only after the write:
    /// the command waits for the removal before it reports success.
    func process(now: Date = Date()) {
        let pending = ClipboardRequest.pending(in: directory)
        guard !pending.isEmpty else { return }
        if let url = ClipboardRequest.toApply(pending, now: now),
           let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) {
            write(text)
        }
        for url in pending { try? FileManager.default.removeItem(at: url) }
    }

    /// Plain text without Stache's own marker, so the clipboard monitor records it like any copy,
    /// as it did when the command wrote the pasteboard itself (decision 038).
    static func writeToPasteboard(_ text: String) {
        StacheInstance.pasteboard.clearContents()
        StacheInstance.pasteboard.setString(text, forType: .string)
    }
}
