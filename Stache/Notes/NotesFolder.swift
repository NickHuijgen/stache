import Foundation

/// Tab order, selection and titles, stored next to the notes as `index.json` (decision 036).
/// The `.md` files hold only the body.
struct NotesIndex: Codable, Equatable, Sendable {
    var order: [UUID] = []
    var selected: UUID?
    /// Title per note id (`uuidString` keys, so the JSON stays an object). Every known note has
    /// an entry, "" when untitled; a note without one gets its leading heading adopted on load.
    var titles: [String: String]? = nil

    func title(for id: UUID) -> String? { titles?[id.uuidString] }
}

/// What the sidebar needs from a note file, read at launch.
struct NoteFileInfo: Equatable, Sendable {
    let id: UUID
    let preview: String
    let modified: Date
    /// A leading heading moved out of the body into the title on this load, if any.
    var adoptedTitle: String? = nil
}

/// File access for the notes folder, off the main actor.
/// Each note is `<uuid>.md`; the folder also holds `index.json`.
actor NotesFolder {
    nonisolated let directory: URL

    nonisolated static var defaultDirectory: URL {
        URL.applicationSupportDirectory
            .appending(path: "Stache", directoryHint: .isDirectory)
            .appending(path: "Notes", directoryHint: .isDirectory)
    }

    /// Where deleted notes go: nil for the macOS Trash. Tests use a folder, so they don't
    /// fill the user's Trash.
    nonisolated let trashDirectory: URL?

    init(directory: URL, trashDirectory: URL? = nil) {
        self.directory = directory
        self.trashDirectory = trashDirectory
    }

    nonisolated var indexURL: URL {
        directory.appending(path: "index.json", directoryHint: .notDirectory)
    }

    nonisolated func fileURL(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).md", directoryHint: .notDirectory)
    }

    /// The index, or nil if there is none yet (first launch with notes).
    func readIndex() -> NotesIndex? {
        guard let data = try? Data(contentsOf: indexURL) else { return nil }
        return try? JSONDecoder().decode(NotesIndex.self, from: data)
    }

    func writeIndex(_ index: NotesIndex) throws {
        try Self.writeIndexBlocking(index, to: indexURL)
    }

    nonisolated static func writeIndexBlocking(_ index: NotesIndex, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(index).write(to: url, options: .atomic)
    }

    /// Every `.md` file in the folder with its preview and modification date (decision 036).
    /// - Notes not in `titled` that start with a heading get it moved into their title:
    ///   the file is rewritten without it.
    /// - Other `.md` files (a note put back from the Trash, or a file dropped in from Finder)
    ///   become notes: they are renamed to `<uuid>.md` first.
    func readNotes(titled: Set<UUID>) -> [NoteFileInfo] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
        else { return [] }
        return urls.compactMap { found in
            guard found.pathExtension.lowercased() == "md",
                  let (id, url) = adopt(found),
                  let text = try? String(contentsOf: url, encoding: .utf8)
            else { return nil }
            let modified = (try? url.resourceValues(forKeys: keys).contentModificationDate) ?? .distantPast
            if !titled.contains(id), let (title, body) = NoteSummary.splitLeadingHeading(text),
               (try? ScratchpadFile.writeBlocking(body, to: url)) != nil {
                // Moving the title out isn't an edit: keep the date the sidebar shows.
                try? FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
                return NoteFileInfo(id: id, preview: NoteSummary.preview(of: body), modified: modified,
                                    adoptedTitle: title)
            }
            return NoteFileInfo(id: id, preview: NoteSummary.preview(of: text), modified: modified)
        }
    }

    /// The note id for a file, renaming files that aren't named `<uuid>.md` yet.
    private func adopt(_ url: URL) -> (UUID, URL)? {
        if let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent), url.pathExtension == "md" {
            return (id, url)
        }
        let id = UUID()
        let target = fileURL(for: id)
        guard (try? FileManager.default.moveItem(at: url, to: target)) != nil else { return nil }
        return (id, target)
    }

    /// Moves the old single scratchpad file into the folder as a note. Returns its id,
    /// or nil if there was nothing to move.
    func adoptLegacyFile(at legacyURL: URL) throws -> UUID? {
        guard FileManager.default.fileExists(atPath: legacyURL.path) else { return nil }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = UUID()
        try FileManager.default.moveItem(at: legacyURL, to: fileURL(for: id))
        return id
    }

    func read(_ id: UUID) throws -> String? {
        let url = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try String(contentsOf: url, encoding: .utf8)
    }

    func write(_ text: String, to id: UUID) throws {
        try ScratchpadFile.writeBlocking(text, to: fileURL(for: id))
    }

    /// Creates an empty file for a note that has none yet (a new note that only got a title),
    /// so it survives a relaunch.
    func createIfMissing(_ id: UUID) throws {
        let url = fileURL(for: id)
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Exclusive create: never replaces text the note's own save wrote in the meantime.
        try? Data().write(to: url, options: .withoutOverwriting)
    }

    /// Moves a deleted note to the Trash so it can be recovered in Finder (decision 036).
    ///
    /// The file is first renamed after the note (`Groceries.md`), so you can recognise it in
    /// the Trash, and the title is written back as its first line (`# Groceries`). Put Back
    /// returns it to this folder, where `readNotes` turns it into a note again, title included.
    /// The rename happens here, not in a temporary folder, because Put Back restores a file
    /// to the folder it was trashed from.
    /// - Parameter text: the note's latest text if it was open (it may have unsaved typing);
    ///   nil to use the file as saved.
    /// - Returns: where the file ended up, or nil if there was nothing to keep.
    @discardableResult
    func trash(_ id: UUID, title: String, text: String?) throws -> URL? {
        let url = fileURL(for: id)
        let body = try text ?? read(id) ?? ""
        let hasTitle = !title.allSatisfy(\.isWhitespace)
        guard hasTitle || !body.allSatisfy(\.isWhitespace) else {
            remove(id) // nothing worth recovering
            return nil
        }
        let contents = hasTitle ? "# \(title)\n\n\(body)" : body
        let named = availableURL(for: Self.fileName(title: title, body: body))
        try ScratchpadFile.writeBlocking(contents, to: named)
        try? FileManager.default.removeItem(at: url)

        guard let trashDirectory else {
            var trashed: NSURL?
            try FileManager.default.trashItem(at: named, resultingItemURL: &trashed)
            return trashed as URL?
        }
        try FileManager.default.createDirectory(at: trashDirectory, withIntermediateDirectories: true)
        let destination = trashDirectory.appending(path: named.lastPathComponent)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: named, to: destination)
        return destination
    }

    /// A readable file name: the title, or the start of the text for an untitled note.
    /// Characters Finder can't use are replaced; the name is capped at 60 characters.
    nonisolated static func fileName(title: String, body: String) -> String {
        let source = title.allSatisfy(\.isWhitespace) ? NoteSummary.preview(of: body) : title
        var name = source
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespaces)
        while name.hasPrefix(".") { name.removeFirst() }
        name = String(name.prefix(60)).trimmingCharacters(in: .whitespaces)
        return (name.isEmpty ? NoteItem.untitledLabel : name) + ".md"
    }

    /// `name` in the notes folder, or `name 2`, `name 3`… if that file exists.
    private func availableURL(for name: String) -> URL {
        let stem = (name as NSString).deletingPathExtension
        var candidate = directory.appending(path: name)
        var number = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appending(path: "\(stem) \(number).md")
            number += 1
        }
        return candidate
    }

    /// Deletes a note file outright (used when there is nothing worth recovering).
    func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: fileURL(for: id))
    }
}
