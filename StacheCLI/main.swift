import AppKit
import Foundation

// `stache`: put text on the clipboard, and add to or read Stache's notes (decision 038).
// Changes to notes, and text to copy, go through the app's inbox; reading goes straight to the files.
// Notes are addressed by id, never by title: titles change and can repeat.

let usage = """
usage: stache <command> [arguments]

  copy [TEXT]                     Put TEXT (or standard input) on the clipboard.
  note add --title TITLE [TEXT]   Add a new note. The body is TEXT or standard input.
                                  Prints the new note's ID.
  note append ID [TEXT]           Add TEXT (or standard input) to the end of note ID.
  note list                       Print every note as "ID<tab>Title", in sidebar order.
  note read ID                    Print note ID: "# Title", a blank line, then its text.

New and changed notes show a dot in Stache's sidebar until they are opened.
"""

struct Failure: Error {
    let message: String
    init(_ message: String) { self.message = message }
}

/// TEXT from the arguments, else standard input (which must not be a terminal).
func text(from arguments: ArraySlice<String>) throws -> String {
    if !arguments.isEmpty { return arguments.joined(separator: " ") }
    guard isatty(STDIN_FILENO) == 0 else {
        throw Failure("no text: pass it as an argument or pipe it in")
    }
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let string = String(data: data, encoding: .utf8) else {
        throw Failure("standard input is not UTF-8 text")
    }
    return string
}

func readIndex() -> NotesIndex {
    NotesIndex.read(from: StachePaths.index(in: StachePaths.notes)) ?? NotesIndex()
}

func displayTitle(_ title: String?) -> String {
    let title = title ?? ""
    return title.allSatisfy(\.isWhitespace) ? "(untitled)" : title
}

/// Notes added with `note add` that Stache hasn't picked up yet (it isn't running): id → title.
func pendingAdds() -> [UUID: String] {
    let files = (try? FileManager.default.contentsOfDirectory(
        at: StachePaths.inbox, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    var adds: [UUID: String] = [:]
    for file in files where file.pathExtension == "json" {
        guard let data = try? Data(contentsOf: file),
              let request = try? JSONDecoder().decode(NoteRequest.self, from: data),
              request.action == .add, let id = request.noteID else { continue }
        adds[id] = request.title
    }
    return adds
}

/// The note with this id, and its title. Notes still waiting in the inbox count too.
func note(_ argument: String?) throws -> (id: UUID, title: String) {
    guard let argument else { throw Failure("missing note ID (see `stache note list`)") }
    guard let id = UUID(uuidString: argument.trimmingCharacters(in: .whitespaces)) else {
        throw Failure("\"\(argument)\" is not a note ID. Notes are addressed by ID: see `stache note list`")
    }
    let index = readIndex()
    if index.order.contains(id) { return (id, index.title(for: id) ?? "") }
    if let title = pendingAdds()[id] { return (id, title) }
    throw Failure("no note with ID \(id.uuidString) (see `stache note list`)")
}

/// Drops the request in the inbox and, if Stache is running, waits briefly for it to be applied.
func submit(_ request: NoteRequest) throws -> String {
    let file = try request.submit(to: StachePaths.inbox)
    let running = !NSRunningApplication.runningApplications(withBundleIdentifier: StacheInstance.bundleID).isEmpty
    guard running else { return "Stache isn't running; it will pick this up when it starts." }
    let deadline = Date().addingTimeInterval(3)
    while FileManager.default.fileExists(atPath: file.path) {
        guard Date() < deadline else { return "Queued; Stache hasn't picked it up yet." }
        usleep(50_000)
    }
    return "Done."
}

/// Asks Stache to put the text on the clipboard, so the command needs no access to the pasteboard
/// and works inside Claude Code's sandbox (decision 046). If Stache doesn't take the request in
/// time (it isn't running), the command takes it back and writes the clipboard itself.
func copy(_ string: String) throws {
    var inboxError: String?
    do {
        let file = try ClipboardRequest.submit(string, to: StachePaths.clipboardInbox)
        let deadline = Date().addingTimeInterval(ClipboardRequest.wait)
        while Date() < deadline {
            if !FileManager.default.fileExists(atPath: file.path) { return }
            usleep(20_000)
        }
        // If removing fails because the file is already gone, Stache took it just now.
        do { try FileManager.default.removeItem(at: file) } catch {
            if !FileManager.default.fileExists(atPath: file.path) { return }
        }
        inboxError = "Stache isn't running"
    } catch {
        inboxError = "couldn't write to Stache's inbox (\(error.localizedDescription))"
    }
    let pasteboard = StacheInstance.pasteboard
    pasteboard.clearContents()
    guard pasteboard.setString(string, forType: .string) else {
        throw Failure("couldn't write to the clipboard: \(inboxError ?? "Stache isn't running"), and the clipboard can't be reached from here")
    }
}

func run(_ arguments: [String]) throws -> String? {
    guard let command = arguments.first else { throw Failure(usage) }
    let rest = arguments.dropFirst()
    switch command {
    case "copy":
        try copy(try text(from: rest))
        return nil
    case "note":
        return try runNote(Array(rest))
    case "-h", "--help", "help":
        return usage
    default:
        throw Failure("unknown command \"\(command)\"\n\n\(usage)")
    }
}

func runNote(_ arguments: [String]) throws -> String? {
    guard let sub = arguments.first else { throw Failure(usage) }
    var rest = Array(arguments.dropFirst())
    switch sub {
    case "add":
        guard let flag = rest.firstIndex(where: { $0 == "--title" || $0 == "-t" }), rest.indices.contains(flag + 1) else {
            throw Failure("note add needs --title TITLE")
        }
        let title = rest[flag + 1]
        rest.removeSubrange(flag...(flag + 1))
        let body = try text(from: rest[...])
        let id = UUID()
        let result = try submit(NoteRequest(action: .add, title: title, body: body, noteID: id))
        return "Added note \"\(displayTitle(title))\" with ID \(id.uuidString). \(result)"
    case "append":
        let (id, title) = try note(rest.first)
        let body = try text(from: rest.dropFirst())
        let result = try submit(NoteRequest(action: .append, title: title, body: body, noteID: id))
        return "Appended to \"\(displayTitle(title))\" (\(id.uuidString)). \(result)"
    case "list":
        let index = readIndex()
        let listed = index.order.map { "\($0.uuidString)\t\(displayTitle(index.title(for: $0)))" }
        let waiting = pendingAdds().filter { !index.order.contains($0.key) }
            .map { "\($0.key.uuidString)\t\(displayTitle($0.value))\t(waiting for Stache)" }
        return (waiting + listed).joined(separator: "\n")
    case "read":
        let (id, title) = try note(rest.first)
        let body = (try? String(contentsOf: StachePaths.noteFile(id, in: StachePaths.notes), encoding: .utf8)) ?? ""
        return "# \(displayTitle(title))\n\n\(body)"
    default:
        throw Failure("unknown note command \"\(sub)\"\n\n\(usage)")
    }
}

do {
    if let output = try run(Array(CommandLine.arguments.dropFirst())) { print(output) }
} catch let failure as Failure {
    FileHandle.standardError.write(Data("stache: \(failure.message)\n".utf8))
    exit(1)
} catch {
    FileHandle.standardError.write(Data("stache: \(error.localizedDescription)\n".utf8))
    exit(1)
}
