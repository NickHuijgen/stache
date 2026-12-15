import Foundation

// Compiled into both the app and the `stache` command-line tool (decision 038).
// The command never writes notes or the index itself: it reads them, and asks Stache to make
// changes by dropping a `NoteRequest` in the inbox folder.

/// Where Stache keeps its files.
enum StachePaths {
    static var support: URL {
        URL.applicationSupportDirectory.appending(path: StacheInstance.supportFolderName, directoryHint: .isDirectory)
    }

    /// One `<uuid>.md` per note, plus `index.json` (decision 036).
    static var notes: URL { support.appending(path: "Notes", directoryHint: .isDirectory) }

    /// Requests from the `stache` command, waiting for the app to apply them.
    static var inbox: URL { support.appending(path: "Inbox", directoryHint: .isDirectory) }

    /// Text from `stache copy`, waiting for the app to put it on the clipboard (decision 046).
    /// Inside `Inbox/`, so one sandbox rule for the inbox covers both kinds of request.
    static var clipboardInbox: URL { inbox.appending(path: "Clipboard", directoryHint: .isDirectory) }

    /// A request file's name: microseconds since 1970, so requests sort in the order they were
    /// made, even one right after the other. Then a UUID, so two at once can't collide.
    static func requestName(at date: Date, extension ext: String) -> String {
        String(format: "%018.0f", date.timeIntervalSince1970 * 1_000_000) + "-\(UUID().uuidString).\(ext)"
    }

    /// Writes a request file atomically without leaving its folder: a hidden temporary file next
    /// to it, then a rename. Foundation's `.atomic` writes its temporary file elsewhere, which
    /// Claude Code's sandbox refuses even when the inbox is allowed (decision 046).
    /// Readers skip hidden files, so they never see a half-written request.
    static func writeRequest(_ data: Data, to url: URL) throws {
        let temporary = url.deletingLastPathComponent().appending(
            path: "." + url.lastPathComponent + ".tmp", directoryHint: .notDirectory)
        try data.write(to: temporary)
        guard rename(temporary.path, url.path) == 0 else {
            let code = errno
            try? FileManager.default.removeItem(at: temporary)
            throw CocoaError(.fileWriteUnknown, userInfo: [NSUnderlyingErrorKey: POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)])
        }
    }

    /// When a request was made, read back from its file name.
    static func requestDate(of url: URL) -> Date? {
        guard let micros = Double(url.lastPathComponent.prefix(while: \.isNumber)) else { return nil }
        return Date(timeIntervalSince1970: micros / 1_000_000)
    }

    static func index(in notes: URL) -> URL {
        notes.appending(path: "index.json", directoryHint: .notDirectory)
    }

    static func noteFile(_ id: UUID, in notes: URL) -> URL {
        notes.appending(path: "\(id.uuidString).md", directoryHint: .notDirectory)
    }
}

/// Tab order, selection and titles, stored next to the notes as `index.json` (decision 036).
/// The `.md` files hold only the body.
struct NotesIndex: Codable, Equatable, Sendable {
    var order: [UUID] = []
    var selected: UUID?
    /// Title per note id (`uuidString` keys, so the JSON stays an object). Every known note has
    /// an entry, "" when untitled; a note without one gets its leading heading adopted on load.
    var titles: [String: String]? = nil
    /// Notes changed by the `stache` command that haven't been opened since (decision 038).
    var unread: [UUID]? = nil
    /// Pinned notes (decision 042). They come first in `order`.
    var pinned: [UUID]? = nil

    func title(for id: UUID) -> String? { titles?[id.uuidString] }

    static func read(from url: URL) -> NotesIndex? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(NotesIndex.self, from: data)
    }
}

/// A change the `stache` command asks the app to make. One JSON file per request in the inbox.
struct NoteRequest: Codable, Equatable, Sendable {
    enum Action: String, Codable, Sendable {
        /// A new note on top of the list.
        case add
        /// Text added to the end of an existing note.
        case append
    }

    var action: Action
    /// The new note's title (add), or the title the note had when the request was made
    /// (append; used to create the note if it was deleted in the meantime).
    var title: String
    var body: String
    /// The note to append to, or the id for the new note. The command picks a new note's id
    /// itself, so it can print it right away. Notes are always addressed by id, never by title,
    /// so renaming a note or giving two notes the same title can't send text to the wrong one.
    var noteID: UUID?

    /// Writes the request into `inbox`. Atomic, and named so requests sort in the order they
    /// were made. Returns the file, so the caller can wait for the app to pick it up.
    func submit(to inbox: URL, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let url = inbox.appending(path: StachePaths.requestName(at: now, extension: "json"), directoryHint: .notDirectory)
        try StachePaths.writeRequest(JSONEncoder().encode(self), to: url)
        return url
    }
}

enum NoteText {
    /// What to insert at the end of `existing` to append `body`: it always starts on a new line.
    static func addition(_ body: String, after existing: String) -> String {
        existing.isEmpty || existing.hasSuffix("\n") ? body : "\n" + body
    }

    static func appending(_ body: String, to existing: String) -> String {
        existing + addition(body, after: existing)
    }
}
