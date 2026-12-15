import Foundation
import Testing
@testable import Stache

/// `stache copy` through the app (decision 046).
@MainActor
struct ClipboardInboxTests {
    private func temporaryInbox() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "StacheClipInbox-\(UUID().uuidString)")
    }

    @Test func requestRoundTripsItsTextAndTime() throws {
        let inbox = temporaryInbox()
        defer { try? FileManager.default.removeItem(at: inbox) }
        let when = Date(timeIntervalSince1970: 1_800_000_000.25)
        let file = try ClipboardRequest.submit("it's $HOME `x`\nline 2", to: inbox, now: when)
        #expect(try String(contentsOf: file, encoding: .utf8) == "it's $HOME `x`\nline 2")
        let read = try #require(StachePaths.requestDate(of: file))
        #expect(abs(read.timeIntervalSince(when)) < 0.001)
    }

    @Test func appliesTheNewestRecentRequestAndRemovesAll() throws {
        let inbox = temporaryInbox()
        defer { try? FileManager.default.removeItem(at: inbox) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try ClipboardRequest.submit("first", to: inbox, now: now.addingTimeInterval(-0.2))
        _ = try ClipboardRequest.submit("second", to: inbox, now: now.addingTimeInterval(-0.1))
        var written: [String] = []
        ClipboardInbox(directory: inbox) { written.append($0) }.process(now: now)
        #expect(written == ["second"])
        #expect(ClipboardRequest.pending(in: inbox).isEmpty)
    }

    @Test func staleRequestsAreDiscardedNotApplied() throws {
        let inbox = temporaryInbox()
        defer { try? FileManager.default.removeItem(at: inbox) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try ClipboardRequest.submit("old", to: inbox, now: now.addingTimeInterval(-ClipboardRequest.maxAge - 1))
        var written: [String] = []
        ClipboardInbox(directory: inbox) { written.append($0) }.process(now: now)
        #expect(written.isEmpty)
        #expect(ClipboardRequest.pending(in: inbox).isEmpty)
    }

    @Test func noteRequestsInTheParentInboxAreLeftAlone() async throws {
        let inbox = temporaryInbox()
        defer { try? FileManager.default.removeItem(at: inbox) }
        let clipboard = inbox.appending(path: "Clipboard")
        _ = try ClipboardRequest.submit("x", to: clipboard)
        let note = try NoteRequest(action: .add, title: "T", body: "b").submit(to: inbox)
        ClipboardInbox(directory: clipboard) { _ in }.process()
        #expect(FileManager.default.fileExists(atPath: note.path))
        #expect(await NoteInbox(directory: inbox).pending().count == 1)
    }
}
