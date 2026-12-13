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

    private func makeLibrary() -> NotesLibrary {
        let library = NotesLibrary(directory: notesDirectory, legacyURL: legacyURL, trashDirectory: trashDirectory)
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
}
