import Foundation
import Testing
@testable import Stache

/// Stands in for the text view: holds the shown note's text and hands it over on switch.
@MainActor
private final class FakeEditor: NoteEditor {
    var document: ScratchpadDocument?
    var string = ""
    var selection = NSRange(location: 0, length: 0)
    var focusCount = 0

    func show(_ document: ScratchpadDocument, selection: NSRange?) {
        self.document?.detach(finalText: string)
        self.document = document
        string = document.currentText
        self.selection = selection ?? NSRange(location: 0, length: 0)
        document.textSource = { [weak self] in self?.string }
    }

    var selectedRange: NSRange { selection }

    func focus() { focusCount += 1 }

    func append(_ text: String) {
        string = NoteText.appending(text, to: string)
        document?.noteEdited()
    }

    /// Simulates typing.
    func type(_ text: String) {
        string = text
        document?.noteEdited()
    }
}

@MainActor
struct NotesLibraryTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "StacheNotesTests-\(UUID().uuidString)")
    private var notesDirectory: URL { root.appending(path: "Notes") }
    private var legacyURL: URL { root.appending(path: "scratchpad.md") }
    private var trashDirectory: URL { root.appending(path: "Trash") }
    private var inboxDirectory: URL { root.appending(path: "Inbox") }

    private func makeLibrary() -> NotesLibrary {
        let library = NotesLibrary(directory: notesDirectory, legacyURL: legacyURL, trashDirectory: trashDirectory,
                                   inboxDirectory: inboxDirectory)
        library.watchFiles = false
        library.indexSaveDelay = .seconds(60)
        return library
    }

    private func file(_ id: UUID) -> URL {
        notesDirectory.appending(path: "\(id.uuidString).md")
    }

    private func contents(_ id: UUID) throws -> String {
        try String(contentsOf: file(id), encoding: .utf8)
    }

    @Test func firstLaunchMovesTheOldScratchpadIn() async throws {
        try ScratchpadFile.writeBlocking("# Notes\nhello", to: legacyURL)
        let library = makeLibrary()
        await library.load()

        #expect(library.notes.count == 1)
        let note = try #require(library.notes.first)
        // The leading heading moved into the title.
        #expect(note.title == "Notes")
        #expect(note.preview == "hello")
        #expect(library.selectedID == note.id)
        #expect(library.active?.currentText == "hello")
        #expect(!FileManager.default.fileExists(atPath: legacyURL.path))
        #expect(try contents(note.id) == "hello")
        // ...and is recorded right away, so it can't be lost.
        let index = try #require(await library.folder.readIndex())
        #expect(index.title(for: note.id) == "Notes")
    }

    @Test func savingBeforeLoadingNeverWipesTheIndex() async throws {
        let id = UUID()
        try ScratchpadFile.writeBlocking("body", to: file(id))
        let saved = NotesIndex(order: [id], selected: id, titles: [id.uuidString: "Keep me"])
        try NotesFolder.writeIndexBlocking(saved, to: notesDirectory.appending(path: "index.json"))

        let library = makeLibrary()
        library.saveSynchronously() // quit during launch
        await library.save()        // drawer closed during launch
        #expect(await library.folder.readIndex() == saved)
    }

    @Test func headingsAreAdoptedOnlyOnce() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let id = try #require(library.selectedID)
        // An untitled note whose body starts with a heading keeps it.
        editor.type("# Section\ntext")
        await library.save()

        let reopened = makeLibrary()
        await reopened.load()
        #expect(reopened.notes.first?.title == "")
        #expect(try contents(id) == "# Section\ntext")
    }

    @Test func filesAddedElsewhereAreAdopted() async throws {
        let id = UUID()
        try ScratchpadFile.writeBlocking("# From Finder\nbody", to: file(id))
        let library = makeLibrary()
        await library.load()
        #expect(library.notes.map(\.title) == ["From Finder"])
        #expect(try contents(id) == "body")
    }

    @Test func anEmptyFolderStartsWithOneEmptyNote() async {
        let library = makeLibrary()
        await library.load()
        #expect(library.notes.count == 1)
        #expect(library.notes.first?.title == "")
        #expect(library.active != nil)
    }

    @Test func orderAndSelectionSurviveARelaunch() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        library.setTitle("First", for: try #require(library.selectedID))
        editor.type("one")
        library.createNote()
        await library.waitUntilOpened()
        library.setTitle("Second", for: try #require(library.selectedID))
        await library.save()
        let order = library.notes.map(\.id)
        #expect(library.notes.map(\.title) == ["Second", "First"])

        let reopened = makeLibrary()
        await reopened.load()
        #expect(reopened.notes.map(\.id) == order)
        #expect(reopened.notes.map(\.title) == ["Second", "First"])
        #expect(reopened.selectedID == order[0])
    }

    @Test func switchingNotesSavesTheOneYouLeave() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("first note")
        library.createNote()
        await library.waitUntilOpened()
        editor.type("second note")

        library.select(first)
        await library.waitUntilOpened()
        #expect(editor.string == "first note")
        // The note we left was saved during the switch.
        let second = try #require(library.notes.first { $0.id != first })
        #expect(try contents(second.id) == "second note")
    }

    @Test func eachNoteKeepsItsCursor() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("some text here")
        editor.selection = NSRange(location: 5, length: 4)
        library.createNote()
        await library.waitUntilOpened()
        editor.type("x")
        library.select(first)
        await library.waitUntilOpened()
        #expect(editor.selection == NSRange(location: 5, length: 4))
    }

    @Test func anEmptyNewNoteIsKeptWhenYouLeaveIt() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("keep me")
        library.createNote()
        await library.waitUntilOpened()
        let empty = try #require(library.selectedID)

        library.select(first)
        await library.waitUntilOpened()
        #expect(library.notes.map(\.id) == [empty, first])

        // ...and survives a relaunch.
        await library.save()
        let reopened = makeLibrary()
        await reopened.load()
        #expect(reopened.notes.map(\.id) == [empty, first])
    }

    @Test func newNoteReusesAnEmptyNoteOnTopAndFocusesTheTitle() async {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let before = library.titleFocusRequest
        library.createNote()
        await library.waitUntilOpened()
        #expect(library.notes.count == 1)
        #expect(library.titleFocusRequest == before + 1)
    }

    @Test func aNoteWithOnlyATitleIsKept() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("body")
        library.createNote()
        await library.waitUntilOpened()
        let titled = try #require(library.selectedID)
        library.setTitle("Just a title", for: titled)
        library.select(first)
        await library.waitUntilOpened()
        #expect(library.notes.map(\.id) == [titled, first])
    }

    @Test func titlesAreOneLineAndSavedInTheIndex() async throws {
        let library = makeLibrary()
        await library.load()
        let id = try #require(library.selectedID)
        library.setTitle("Two\nlines", for: id)
        #expect(library.selectedNote?.title == "Two lines")
        await library.save()
        let index = try #require(await library.folder.readIndex())
        #expect(index.title(for: id) == "Two lines")
    }

    @Test func dragReordering() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        for text in ["a", "b", "c"] {
            editor.type(text)
            library.createNote()
            await library.waitUntilOpened()
        }
        editor.type("d")
        let ids = library.notes.map(\.id) // d, c, b, a
        library.move(ids[3], to: ids[0])
        #expect(library.notes.map(\.id) == [ids[3], ids[0], ids[1], ids[2]])
        library.move(ids[3], to: ids[2])
        #expect(library.notes.map(\.id) == [ids[0], ids[1], ids[2], ids[3]])
        library.move(ids[1], to: ids[1])
        #expect(library.notes.map(\.id) == ids)
    }

    @Test func deletingTheOpenNoteOpensItsNeighbour() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("first")
        library.createNote()
        await library.waitUntilOpened()
        editor.type("doomed")
        let doomed = try #require(library.selectedID)

        await library.delete(doomed)?.value
        await library.waitUntilOpened()
        #expect(library.notes.map(\.id) == [first])
        #expect(library.selectedID == first)
        #expect(editor.string == "first")
        // The note's file is gone from the folder, and isn't written back afterwards.
        try await Task.sleep(for: .milliseconds(50))
        #expect(!FileManager.default.fileExists(atPath: file(doomed).path))
        // Its unsaved typing went to the Trash with it.
        let trashed = try String(contentsOf: trashDirectory.appending(path: "doomed.md"), encoding: .utf8)
        #expect(trashed == "doomed")
    }

    @Test func aTrashedNoteIsNamedAfterItsTitleAndPutBackRestoresIt() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let first = try #require(library.selectedID)
        editor.type("keep")
        library.createNote()
        await library.waitUntilOpened()
        let doomed = try #require(library.selectedID)
        library.setTitle("Groceries", for: doomed)
        editor.type("- milk")
        library.select(first)
        await library.waitUntilOpened()

        await library.delete(doomed)?.value
        let trashed = trashDirectory.appending(path: "Groceries.md")
        #expect(try String(contentsOf: trashed, encoding: .utf8) == "# Groceries\n\n- milk")
        await library.save()

        // Put Back: the file returns to the notes folder under its readable name.
        try FileManager.default.moveItem(at: trashed, to: notesDirectory.appending(path: "Groceries.md"))
        let reopened = makeLibrary()
        await reopened.load()
        let restored = try #require(reopened.notes.first)
        #expect(restored.title == "Groceries")
        #expect(restored.preview == "milk")
        #expect(try contents(restored.id) == "- milk")
        #expect(reopened.notes.count == 2)
    }

    @Test func trashedFileNames() {
        #expect(NotesFolder.fileName(title: "Groceries", body: "x") == "Groceries.md")
        #expect(NotesFolder.fileName(title: "a/b: c", body: "") == "a-b- c.md")
        #expect(NotesFolder.fileName(title: "", body: "\n- call **Wessel**") == "call Wessel.md")
        #expect(NotesFolder.fileName(title: "", body: "") == "(untitled).md")
        #expect(NotesFolder.fileName(title: "..hidden", body: "") == "hidden.md")
        #expect(NotesFolder.fileName(title: String(repeating: "x", count: 100), body: "").count == 63)
    }

    @Test func trashingTwoNotesWithTheSameTitleKeepsBoth() async throws {
        let folder = NotesFolder(directory: notesDirectory, trashDirectory: trashDirectory)
        let a = UUID(), b = UUID()
        try await folder.write("one", to: a)
        try await folder.write("two", to: b)
        let first = try await folder.trash(a, title: "Same", text: nil)
        try FileManager.default.moveItem(at: #require(first), to: notesDirectory.appending(path: "Same.md"))
        let second = try await folder.trash(b, title: "Same", text: nil)
        #expect(second?.lastPathComponent == "Same 2.md")
    }

    @Test func anEmptyNoteIsDeletedNotTrashed() async throws {
        let folder = NotesFolder(directory: notesDirectory, trashDirectory: trashDirectory)
        let id = UUID()
        try await folder.write("  \n", to: id)
        let result = try await folder.trash(id, title: "", text: nil)
        #expect(result == nil)
        #expect(!FileManager.default.fileExists(atPath: file(id).path))
    }

    @Test func deletingTheLastNoteLeavesAnEmptyOne() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let only = try #require(library.selectedID)
        await library.delete(only)?.value
        await library.waitUntilOpened()
        #expect(library.notes.count == 1)
        #expect(library.selectedID != only)
    }

    @Test func nextAndPreviousWrapAround() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        editor.type("a")
        library.createNote()
        await library.waitUntilOpened()
        editor.type("b")
        let ids = library.notes.map(\.id)
        library.selectNext()
        await library.waitUntilOpened()
        #expect(library.selectedID == ids[1])
        library.selectNext()
        await library.waitUntilOpened()
        #expect(library.selectedID == ids[0])
        library.selectPrevious()
        await library.waitUntilOpened()
        #expect(library.selectedID == ids[1])
    }

    @Test func livePreviewWhileTyping() async {
        let library = makeLibrary()
        await library.load()
        library.activeTextChanged(preview: "preview")
        #expect(library.notes.first?.preview == "preview")
    }

    @Test func filesMissingFromTheIndexComeFirstAndDuplicatesAreDropped() {
        let a = UUID(), b = UUID(), c = UUID()
        let files = [
            NoteFileInfo(id: a, preview: "", modified: .distantPast),
            NoteFileInfo(id: b, preview: "", modified: .distantPast),
            NoteFileInfo(id: c, preview: "", modified: .now, adoptedTitle: "C"),
        ]
        let gone = UUID()
        let index = NotesIndex(order: [b, gone, a, b], titles: [a.uuidString: "A", b.uuidString: ""])
        let ordered = NotesLibrary.ordered(files, index: index)
        #expect(ordered.map(\.id) == [c, b, a])
        #expect(ordered.map(\.title) == ["C", "", "A"])
    }

    // MARK: - Requests from the `stache` command (decision 038)

    private func submit(_ request: NoteRequest) throws {
        _ = try request.submit(to: inboxDirectory)
    }

    private func inboxIsEmpty() -> Bool {
        ((try? FileManager.default.contentsOfDirectory(atPath: inboxDirectory.path)) ?? []).isEmpty
    }

    @Test func addRequestsMadeWhileQuitArriveOnLoadAsNewNotesOnTop() async throws {
        try submit(NoteRequest(action: .add, title: "  Deploy steps ", body: "1. build\n2. ship"))
        let library = makeLibrary()
        await library.load()

        let note = try #require(library.notes.first)
        #expect(note.title == "Deploy steps")
        #expect(note.preview == "build")
        #expect(note.isNew)
        #expect(try contents(note.id) == "1. build\n2. ship")
        #expect(inboxIsEmpty())
        // The open note doesn't change.
        #expect(library.selectedID != note.id)
    }

    @Test func newFlagIsSavedAndClearedWhenTheNoteIsOpened() async throws {
        let library = makeLibrary()
        await library.load()
        try submit(NoteRequest(action: .add, title: "From Claude", body: "hi"))
        await library.processInbox()
        let id = try #require(library.notes.first?.id)
        // Written before the request is removed, so the command can read it right away.
        #expect(await library.folder.readIndex()?.unread == [id])
        #expect(await library.folder.readIndex()?.title(for: id) == "From Claude")

        let reopened = makeLibrary()
        await reopened.load()
        #expect(reopened.notes.first { $0.id == id }?.isNew == true)
        reopened.select(id)
        await reopened.waitUntilOpened()
        #expect(reopened.notes.first { $0.id == id }?.isNew == false)
        await reopened.save()
        #expect(await reopened.folder.readIndex()?.unread == nil)
    }

    @Test func appendToANoteThatIsNotOpenWritesItsFile() async throws {
        let id = UUID()
        try ScratchpadFile.writeBlocking("- milk", to: file(id))
        let open = UUID()
        try ScratchpadFile.writeBlocking("other", to: file(open))
        try NotesFolder.writeIndexBlocking(
            NotesIndex(order: [open, id], selected: open, titles: [id.uuidString: "Groceries", open.uuidString: ""]),
            to: notesDirectory.appending(path: "index.json"))
        try submit(NoteRequest(action: .append, title: "Groceries", body: "- eggs", noteID: id))

        let library = makeLibrary()
        await library.load()
        #expect(try contents(id) == "- milk\n- eggs")
        #expect(library.notes.first { $0.id == id }?.isNew == true)
        #expect(library.notes.count == 2)
    }

    @Test func appendToTheOpenNoteGoesThroughTheEditor() async throws {
        let library = makeLibrary()
        let editor = FakeEditor()
        library.attach(editor)
        await library.load()
        let id = try #require(library.selectedID)
        editor.type("typed, not saved yet\n")

        try submit(NoteRequest(action: .append, title: "", body: "added", noteID: id))
        await library.processInbox()
        #expect(editor.string == "typed, not saved yet\nadded")
        await library.save()
        #expect(try contents(id) == "typed, not saved yet\nadded")
    }

    @Test func appendToADeletedNoteMakesANewNoteWithTheSameID() async throws {
        let library = makeLibrary()
        await library.load()
        let id = UUID()
        try submit(NoteRequest(action: .append, title: "Gone", body: "kept", noteID: id))
        await library.processInbox()
        #expect(library.notes.first?.id == id)
        #expect(library.notes.first?.title == "Gone")
        #expect(library.notes.first?.isNew == true)
        #expect(library.notes.count == 2)
    }

    @Test func addUsesTheRequestedIDAndIsAppliedOnlyOnce() async throws {
        let library = makeLibrary()
        await library.load()
        let id = UUID()
        let request = NoteRequest(action: .add, title: "Once", body: "body", noteID: id)
        try submit(request)
        await library.processInbox()
        try submit(request) // e.g. replayed after a crash
        await library.processInbox()
        #expect(library.notes.filter { $0.id == id }.count == 1)
        #expect(library.notes.count == 2)
        #expect(try contents(id) == "body")
    }

    @Test func notesWithTheSameTitleAreAddressedByID() async throws {
        let library = makeLibrary()
        await library.load()
        let first = UUID(), second = UUID()
        let start = Date()
        let requests = [
            NoteRequest(action: .add, title: "Same", body: "one", noteID: first),
            NoteRequest(action: .add, title: "Same", body: "two", noteID: second),
            NoteRequest(action: .append, title: "Same", body: "more", noteID: first),
        ]
        for (offset, request) in requests.enumerated() {
            _ = try request.submit(to: inboxDirectory, now: start.addingTimeInterval(Double(offset) / 1_000))
        }
        await library.processInbox()
        #expect(try contents(first) == "one\nmore")
        #expect(try contents(second) == "two")
    }

    @Test func unreadableRequestsAreRemoved() async throws {
        try FileManager.default.createDirectory(at: inboxDirectory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: inboxDirectory.appending(path: "0-bad.json"))
        let library = makeLibrary()
        await library.load()
        #expect(inboxIsEmpty())
        #expect(library.lastError != nil)
        #expect(library.notes.count == 1)
    }

    @Test func requestsAreAppliedInTheOrderTheyWereMade() async throws {
        let id = UUID()
        try ScratchpadFile.writeBlocking("", to: file(id))
        try NotesFolder.writeIndexBlocking(NotesIndex(order: [id], selected: nil, titles: [id.uuidString: "Log"]),
                                           to: notesDirectory.appending(path: "index.json"))
        let library = makeLibrary()
        await library.load()
        let start = Date()
        for (offset, line) in ["one", "two", "three"].enumerated() {
            _ = try NoteRequest(action: .append, title: "Log", body: line + "\n", noteID: id)
                .submit(to: inboxDirectory, now: start.addingTimeInterval(Double(offset)))
        }
        await library.processInbox()
        // It's the open note: saved before the requests are removed, like the index.
        #expect(try contents(id) == "one\ntwo\nthree\n")
    }

    // MARK: - Pinning and search (decision 042)

    /// A loaded library with notes titled `titles`, in that sidebar order.
    private func libraryWith(_ titles: [String]) async throws -> (NotesLibrary, [UUID]) {
        let ids = titles.map { _ in UUID() }
        for id in ids { try ScratchpadFile.writeBlocking("", to: file(id)) }
        try NotesFolder.writeIndexBlocking(
            NotesIndex(order: ids, selected: ids[0],
                       titles: Dictionary(uniqueKeysWithValues: zip(ids.map(\.uuidString), titles))),
            to: notesDirectory.appending(path: "index.json"))
        let library = makeLibrary()
        await library.load()
        return (library, ids)
    }

    @Test func pinningMovesANoteToTheTopAndUnpinningBelowThePins() async throws {
        let (library, ids) = try await libraryWith(["A", "B", "C", "D"])
        library.togglePin(ids[2])
        library.togglePin(ids[3])
        #expect(library.notes.map(\.title) == ["D", "C", "A", "B"])
        #expect(library.notes.map(\.pinned) == [true, true, false, false])

        library.togglePin(ids[3])
        #expect(library.notes.map(\.title) == ["C", "D", "A", "B"])
        #expect(library.pinnedCount == 1)
    }

    @Test func pinsAreSavedAndComeFirstOnLoad() async throws {
        let (library, ids) = try await libraryWith(["A", "B", "C"])
        library.togglePin(ids[1])
        await library.save()
        #expect(await library.folder.readIndex()?.pinned == [ids[1]])

        let reopened = makeLibrary()
        await reopened.load()
        #expect(reopened.notes.map(\.title) == ["B", "A", "C"])
        #expect(reopened.notes.first?.pinned == true)
    }

    @Test func pinningStopsAtTheCap() async throws {
        let titles = (0...NotesLibrary.maxPinned).map { "Note \($0)" }
        let (library, ids) = try await libraryWith(titles)
        for id in ids.dropLast() { #expect(library.togglePin(id)) }
        #expect(!library.togglePin(ids.last!))
        #expect(library.pinnedCount == NotesLibrary.maxPinned)
        #expect(library.notes.last?.id == ids.last)
    }

    @Test func newNotesGoBelowThePins() async throws {
        let (library, ids) = try await libraryWith(["Pinned", "Other"])
        library.togglePin(ids[0])
        library.createNote()
        #expect(library.notes.map(\.title) == ["Pinned", "", "Other"])

        try submit(NoteRequest(action: .add, title: "From Claude", body: "x", noteID: UUID()))
        await library.processInbox()
        #expect(library.notes.map(\.title) == ["Pinned", "From Claude", "", "Other"])
    }

    @Test func notesOnlyMoveWithinTheirSection() async throws {
        let (library, ids) = try await libraryWith(["A", "B", "C"])
        library.togglePin(ids[0])
        library.move(ids[1], to: ids[0]) // across sections: refused
        #expect(library.notes.map(\.title) == ["A", "B", "C"])
        library.move(ids[2], to: ids[1])
        #expect(library.notes.map(\.title) == ["A", "C", "B"])
    }

    @Test func searchMatchesTitlesOrAnExactID() {
        let a = UUID(), b = UUID(), c = UUID()
        let notes = [
            NoteItem(id: a, title: "Groceries", preview: "milk", modified: .now),
            NoteItem(id: b, title: "Deploy steps", preview: "groceries are not searched", modified: .now),
            NoteItem(id: c, title: "", preview: "", modified: .now),
        ]
        #expect(NotesLibrary.search("", in: notes).map(\.id) == [a, b, c])
        #expect(NotesLibrary.search("  GROC ", in: notes).map(\.id) == [a])
        #expect(NotesLibrary.search("e", in: notes).map(\.id) == [a, b])
        // An exact ID, in any case, finds that note, untitled or not.
        #expect(NotesLibrary.search(c.uuidString.lowercased(), in: notes).map(\.id) == [c])
        // Part of an ID doesn't.
        #expect(NotesLibrary.search(String(c.uuidString.prefix(8)), in: notes).isEmpty)
    }
}
