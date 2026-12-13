import Foundation
import Testing
@testable import Stache

@MainActor
struct ScratchpadDocumentTests {
    private func makeDocument() -> (ScratchpadDocument, URL) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "StacheTests-\(UUID().uuidString)")
        let url = folder.appending(path: "scratchpad.md")
        return (ScratchpadDocument(fileURL: url), url)
    }

    @Test func loadsSavesAndCreatesTheFolder() async throws {
        let (document, url) = makeDocument()
        await document.start(watch: false)
        let initial = document.currentText
        #expect(initial == "")

        var live = "# Hello"
        document.textSource = { live }
        document.noteEdited()
        await document.save()
        let saved = try String(contentsOf: url, encoding: .utf8)
        #expect(saved == "# Hello")
        #expect(!document.isDirty)

        live = "changed"
        document.saveSynchronously() // not dirty: nothing written
        let unchanged = try String(contentsOf: url, encoding: .utf8)
        #expect(unchanged == "# Hello")
    }

    @Test func externalChangeReplacesTextWhenThereAreNoLocalEdits() async {
        let (document, _) = makeDocument()
        await document.start(watch: false)
        var shown: String?
        document.onExternalChange = { shown = $0 }
        document.handleDiskContents("from elsewhere")
        #expect(shown == "from elsewhere")
        #expect(document.currentText == "from elsewhere")
    }

    @Test func unsavedLocalEditsWinOverExternalChanges() async {
        let (document, _) = makeDocument()
        await document.start(watch: false)
        document.textSource = { "my edits" }
        document.saveDelay = .seconds(60)
        document.noteEdited()
        var shown: String?
        document.onExternalChange = { shown = $0 }
        document.handleDiskContents("from elsewhere")
        #expect(shown == nil)
        #expect(document.isDirty)
    }

    @Test func ownWritesAndMissingFilesAreIgnored() async {
        let (document, _) = makeDocument()
        await document.start(watch: false)
        document.textSource = { "mine" }
        document.noteEdited()
        await document.save()
        var calls = 0
        document.onExternalChange = { _ in calls += 1 }
        document.handleDiskContents("mine")
        document.handleDiskContents(nil)
        #expect(calls == 0)
    }

    @Test func debouncedAutosave() async throws {
        let (document, url) = makeDocument()
        await document.start(watch: false)
        document.saveDelay = .milliseconds(50)
        document.textSource = { "autosaved" }
        document.noteEdited()
        try await Task.sleep(for: .milliseconds(400))
        let saved = try String(contentsOf: url, encoding: .utf8)
        #expect(saved == "autosaved")
    }

    @Test func watcherPicksUpExternalWrites() async throws {
        let (document, url) = makeDocument()
        try ScratchpadFile.writeBlocking("first", to: url)
        await document.start(watch: true)
        var shown: String?
        document.onExternalChange = { shown = $0 }
        try await Task.sleep(for: .milliseconds(100))
        try ScratchpadFile.writeBlocking("second", to: url) // atomic replace, like most editors
        for _ in 0..<40 where shown == nil {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(shown == "second")
        document.stop()
    }
}
