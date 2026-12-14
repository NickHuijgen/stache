import Foundation
import Observation

/// One note's content and its persistence (`NotesLibrary` owns the open one).
///
/// Source of truth is a plain markdown file. While the editor shows this note, the text view
/// holds the live text; the document only gets a cheap "edited" ping per keystroke and pulls
/// the full text when it saves (debounced), so typing never does whole-document work here.
@MainActor
@Observable
final class ScratchpadDocument {
    /// Where the single scratchpad lived before notes (decision 036). Moved into the notes folder on first launch.
    nonisolated static var legacyURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Stache", directoryHint: .isDirectory)
            .appending(path: "scratchpad.md", directoryHint: .notDirectory)
    }

    /// Last save or load error, if any (for display; cleared on success).
    private(set) var lastError: String?

    @ObservationIgnored let fileURL: URL
    @ObservationIgnored var saveDelay: Duration = .seconds(1)
    /// Provided by the text view: the live text, or nil once the view is gone
    /// (then the document's own copy is used).
    @ObservationIgnored var textSource: (@MainActor () -> String?)?
    /// Provided by the text view: replace the shown text after an external change on disk.
    @ObservationIgnored var onExternalChange: (@MainActor (String) -> Void)?
    /// Called after each successful save with the saved text.
    @ObservationIgnored var onSaved: (@MainActor (String) -> Void)?

    @ObservationIgnored private(set) var isDirty = false
    @ObservationIgnored private var text = ""
    /// What we believe is on disk (last load or successful save).
    @ObservationIgnored private var diskText = ""
    @ObservationIgnored private let file: ScratchpadFile
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var watcher: FileWatcher?
    /// Set once the note is deleted: nothing is saved after that.
    @ObservationIgnored private(set) var isDiscarded = false

    init(fileURL: URL) {
        self.fileURL = fileURL
        file = ScratchpadFile(url: fileURL)
    }

    /// The current text: the live view's text if attached, else the last loaded/saved text.
    var currentText: String { textSource?() ?? text }

    /// Loads the file and starts watching it for changes made elsewhere.
    func start(watch: Bool = true) async {
        do {
            let loaded = try await file.read() ?? ""
            text = loaded
            diskText = loaded
            lastError = nil
            onExternalChange?(loaded)
        } catch {
            lastError = "Couldn't read note: \(error.localizedDescription)"
        }
        if watch { startWatching() }
    }

    /// Stops watching the file. A pending save still happens.
    func stop() {
        watcher = nil
    }

    /// The editor stops showing this note: keep its final text and save it if it has unsaved edits.
    func detach(finalText: String) {
        textSource = nil
        onExternalChange = nil
        text = finalText
        if isDirty { Task { await save() } }
    }

    /// The note was deleted: drop unsaved edits and never write the file again.
    func discard() {
        isDiscarded = true
        isDirty = false
        saveTask?.cancel()
        stop()
    }

    /// Called by the text view on every edit. Cheap: marks dirty and restarts the debounce.
    func noteEdited() {
        isDirty = true
        saveTask?.cancel()
        let delay = saveDelay
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.save()
        }
    }

    /// Adds text to the end while no editor shows this note (`stache note append`, decision 038).
    /// When an editor shows it, the editor appends instead, so the change is undoable.
    func append(_ body: String) {
        text = NoteText.appending(body, to: currentText)
        noteEdited()
    }

    /// Saves now if there are unsaved edits (file I/O happens off the main actor).
    func save() async {
        saveTask?.cancel()
        guard isDirty, !isDiscarded else { return }
        let snapshot = currentText
        text = snapshot
        isDirty = false
        do {
            try await file.write(snapshot)
            diskText = snapshot
            lastError = nil
            onSaved?(snapshot)
        } catch {
            isDirty = true
            lastError = "Couldn't save note: \(error.localizedDescription)"
        }
    }

    /// Blocking save for app quit, where an async save would not finish in time.
    func saveSynchronously() {
        saveTask?.cancel()
        guard isDirty, !isDiscarded else { return }
        let snapshot = currentText
        do {
            try ScratchpadFile.writeBlocking(snapshot, to: fileURL)
            text = snapshot
            diskText = snapshot
            isDirty = false
            onSaved?(snapshot)
        } catch {
            lastError = "Couldn't save note: \(error.localizedDescription)"
        }
    }

    /// Decides what to do with the file's contents after a change on disk.
    /// - Own writes (content equals what we wrote or what we show) are ignored.
    /// - With unsaved local edits, local wins: the next save overwrites the file.
    /// - Otherwise the new contents replace the text.
    /// - A missing file (`nil`) is ignored; the next save recreates it.
    func handleDiskContents(_ contents: String?) {
        guard let contents else { return }
        if contents == diskText || isDiscarded { return }
        if contents == currentText {
            diskText = contents
            return
        }
        guard !isDirty else { return }
        text = contents
        diskText = contents
        onExternalChange?(contents)
    }

    private func startWatching() {
        watcher = FileWatcher(fileURL: fileURL) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let contents = try? await self.file.read()
                self.handleDiskContents(contents)
            }
        }
    }
}

/// File access for the scratchpad, isolated off the main actor.
actor ScratchpadFile {
    let url: URL

    init(url: URL) {
        self.url = url
    }

    /// Contents of the file, or nil if it doesn't exist.
    func read() throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try String(contentsOf: url, encoding: .utf8)
    }

    func write(_ text: String) throws {
        try Self.writeBlocking(text, to: url)
    }

    /// Atomic write, creating the folder if needed.
    nonisolated static func writeBlocking(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}

/// Watches a file for changes made by other apps.
///
/// Watches both the containing folder (atomic saves replace the file, which only shows up
/// as a folder change) and the file itself (in-place writes). The file watch is re-armed
/// on every folder change because the file's inode may have changed.
final class FileWatcher: Sendable {
    private let queue = DispatchQueue(label: "app.stache.filewatcher", qos: .utility)
    private let state: State

    private final class State: @unchecked Sendable {
        // Only touched on `queue`.
        var folderSource: DispatchSourceFileSystemObject?
        var fileSource: DispatchSourceFileSystemObject?
    }

    init?(fileURL: URL, onChange: @escaping @Sendable () -> Void) {
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let folderFD = open(folder.path, O_EVTONLY)
        guard folderFD >= 0 else { return nil }

        let state = State()
        self.state = state
        let queue = self.queue

        @Sendable func armFileWatch() {
            state.fileSource?.cancel()
            state.fileSource = nil
            let fd = open(fileURL.path, O_EVTONLY)
            guard fd >= 0 else { return }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd, eventMask: [.write, .extend, .delete, .rename], queue: queue)
            source.setEventHandler(handler: onChange)
            source.setCancelHandler { close(fd) }
            source.resume()
            state.fileSource = source
        }

        let folderSource = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: folderFD, eventMask: [.write], queue: queue)
        folderSource.setEventHandler {
            armFileWatch()
            onChange()
        }
        folderSource.setCancelHandler { close(folderFD) }
        queue.async {
            state.folderSource = folderSource
            folderSource.resume()
            armFileWatch()
        }
    }

    deinit {
        let state = state
        queue.async {
            state.folderSource?.cancel()
            state.fileSource?.cancel()
        }
    }
}
