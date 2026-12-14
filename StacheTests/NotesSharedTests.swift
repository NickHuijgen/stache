import Foundation
import Testing
@testable import Stache

/// The pieces the `stache` command shares with the app (decision 038).
struct NotesSharedTests {
    @Test func appendedTextStartsOnANewLine() {
        #expect(NoteText.appending("b", to: "") == "b")
        #expect(NoteText.appending("b", to: "a") == "a\nb")
        #expect(NoteText.appending("b", to: "a\n") == "a\nb")
        #expect(NoteText.appending("b", to: "a\n\n") == "a\n\nb")
    }

    private let a = UUID()

    @Test func requestsRoundTripAndSortInTheOrderTheyWereMade() throws {
        let inbox = FileManager.default.temporaryDirectory.appending(path: "StacheInbox-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: inbox) }
        let first = NoteRequest(action: .add, title: "T", body: "x")
        let second = NoteRequest(action: .append, title: "T", body: "y", noteID: a)
        let late = try second.submit(to: inbox, now: Date(timeIntervalSince1970: 2_000_000_000))
        let early = try first.submit(to: inbox, now: Date(timeIntervalSince1970: 1_000_000_000))
        #expect(early.lastPathComponent < late.lastPathComponent)
        #expect(try JSONDecoder().decode(NoteRequest.self, from: Data(contentsOf: late)) == second)
    }

    @Test func indexWithoutUnreadStillDecodes() throws {
        let json = #"{"order":[],"titles":{}}"#
        let index = try JSONDecoder().decode(NotesIndex.self, from: Data(json.utf8))
        #expect(index.unread == nil)
    }
}
