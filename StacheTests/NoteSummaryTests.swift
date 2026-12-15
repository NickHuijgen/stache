import AppKit
import Testing
@testable import Stache

struct NoteSummaryTests {
    // MARK: Preview

    @Test func previewIsTheFirstNonBlankLine() {
        #expect(NoteSummary.preview(of: "\n\n  \n- milk\n- eggs") == "milk")
        #expect(NoteSummary.preview(of: "**Platform MCP uitzetten** einde van de dag\nmore")
            == "Platform MCP uitzetten einde van de dag")
        #expect(NoteSummary.preview(of: "") == "")
        #expect(NoteSummary.preview(of: "  \n\n") == "")
    }

    @Test func previewSkipsCodeFenceLines() {
        #expect(NoteSummary.preview(of: "```swift\nlet x = 1") == "let x = 1")
    }

    @Test func previewDropsMarkdownMarkers() {
        #expect(NoteSummary.previewText("- [ ] buy **milk**") == "buy milk")
        #expect(NoteSummary.previewText("  1. first") == "first")
        #expect(NoteSummary.previewText("> - quoted item") == "quoted item")
        #expect(NoteSummary.previewText("## Section") == "Section")
        #expect(NoteSummary.previewText("see [docs](https://example.com)") == "see docs")
        #expect(NoteSummary.previewText("a    b\tc") == "a b c")
    }

    @Test func previewIsCapped() {
        let long = String(repeating: "x", count: 500)
        #expect(NoteSummary.previewText(long).count == NoteSummary.previewLimit)
    }

    @Test func onlyTheStartOfALongNoteIsRead() {
        let text = "\n" + String(repeating: "line\n", count: 100_000)
        #expect(NoteSummary.preview(of: text) == "line")
    }

    // MARK: Headings

    @Test func headingEdgeCases() {
        #expect(NoteSummary.headingText("# Title ##") == "Title")
        #expect(NoteSummary.headingText("###### Six") == "Six")
        #expect(NoteSummary.headingText("####### Seven") == nil)
        #expect(NoteSummary.headingText("#hashtag") == nil)
        #expect(NoteSummary.headingText("# ") == nil)
        #expect(NoteSummary.headingText("##") == nil)
        #expect(NoteSummary.headingText("# **Bold** `code` [link](https://x.y)") == "Bold code link")
        #expect(NoteSummary.headingText("# C# notes") == "C# notes")
    }

    // MARK: Moving a leading heading into the title

    @Test func aLeadingHeadingBecomesTheTitle() throws {
        let split = try #require(NoteSummary.splitLeadingHeading("# Notes\n\nTest\n\n"))
        #expect(split.title == "Notes")
        #expect(split.body == "Test\n\n")
    }

    @Test func leadingBlankLinesBeforeTheHeadingAreDropped() throws {
        let split = try #require(NoteSummary.splitLeadingHeading("\n## Plan\nStep one"))
        #expect(split.title == "Plan")
        #expect(split.body == "Step one")
    }

    @Test func aHeadingOnlyNoteLeavesAnEmptyBody() throws {
        let split = try #require(NoteSummary.splitLeadingHeading("# a\n\n"))
        #expect(split.title == "a")
        #expect(split.body == "")
    }

    @Test func noLeadingHeadingNoSplit() {
        #expect(NoteSummary.splitLeadingHeading("intro\n# Later") == nil)
        #expect(NoteSummary.splitLeadingHeading("") == nil)
        #expect(NoteSummary.splitLeadingHeading("#hashtag first") == nil)
    }

    @Test func titlesAreOneLine() {
        #expect(NoteSummary.cleanTitle("a\nb") == "a b")
    }
}

struct NotesKeyCommandTests {
    private func command(_ keyCode: UInt16, _ chars: String, _ flags: NSEvent.ModifierFlags) -> NotesKeyCommand? {
        NotesKeyCommand(keyCode: keyCode, charactersIgnoringModifiers: chars, modifierFlags: flags)
    }

    @Test func shortcuts() {
        #expect(command(45, "n", .command) == .newNote)
        #expect(command(48, "\t", .control) == .nextNote)
        #expect(command(48, "\t", [.control, .shift]) == .previousNote)
        #expect(command(30, "}", [.command, .shift]) == .nextNote)
        #expect(command(33, "{", [.command, .shift]) == .previousNote)
        #expect(command(1, "s", [.command, .option]) == .toggleSidebar)
        #expect(command(44, "/", .command) == .toggleMarkdownHelp)
    }

    @Test func otherKeysPassThrough() {
        #expect(command(45, "n", [.command, .shift]) == nil)
        #expect(command(1, "s", .command) == nil)
        #expect(command(48, "\t", []) == nil)
        #expect(command(30, "]", .command) == nil) // ⌘] stays with the text view
        #expect(command(45, "n", []) == nil)
        #expect(command(44, "/", []) == nil) // a plain / is typed
    }

    @Test func capsLockAndFunctionFlagsAreIgnored() {
        #expect(command(45, "n", [.command, .capsLock]) == .newNote)
    }
}

struct NoteDateTextTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func yesterdayAndOlder() {
        let now = date(13)
        #expect(NoteDateText.string(for: date(12), now: now, calendar: calendar) == "Yesterday")
        #expect(NoteDateText.string(for: date(13, 9), now: now, calendar: calendar)
            == date(13, 9).formatted(date: .omitted, time: .shortened))
        #expect(NoteDateText.string(for: date(1), now: now, calendar: calendar)
            == date(1).formatted(date: .numeric, time: .omitted))
    }
}
