import Foundation
import Testing
@testable import Stache

private typealias S = MarkdownStyler
private typealias Span = MarkdownStyler.Span

private func style(_ line: String) -> [Span] {
    S.styleLine(line, fence: .none)
}

/// `LineSource` over a plain string with fence kinds stored per paragraph start.
private struct StringSource: MarkdownStyler.LineSource {
    var text: NSString
    var stored: [Int: MarkdownStyler.FenceKind] = [:]

    func storedFenceKind(at location: Int) -> MarkdownStyler.FenceKind? { stored[location] }

    /// Styles everything and records the fence kinds, like a freshly loaded document.
    static func styled(_ string: String) -> StringSource {
        var source = StringSource(text: string as NSString)
        let plan = S.restylePlan(source, edited: NSRange(location: 0, length: source.text.length))
        for paragraph in plan { source.stored[paragraph.range.location] = paragraph.fence }
        return source
    }

    /// Replaces `range` with `replacement` and returns the source plus the edited range,
    /// moving stored fence kinds like `NSTextStorage` moves attributes. Paragraphs whose start
    /// falls inside the replaced range lose their stored kind (it is restyled anyway).
    func replacing(_ range: NSRange, with replacement: String) -> (StringSource, NSRange) {
        let newText = text.replacingCharacters(in: range, with: replacement) as NSString
        let inserted = (replacement as NSString).length
        let delta = inserted - range.length
        var moved: [Int: MarkdownStyler.FenceKind] = [:]
        for (location, kind) in stored {
            if location < range.location || (location == range.location && range.length == 0) {
                moved[location] = kind
            } else if location >= NSMaxRange(range), location > range.location {
                moved[location + delta] = kind
            }
        }
        return (StringSource(text: newText, stored: moved), NSRange(location: range.location, length: inserted))
    }
}

struct MarkdownStylerHeadingTests {
    @Test(arguments: [("# Title", 1), ("## Title", 2), ("### Title", 3)])
    func headings(line: String, level: Int) {
        let spans = style(line)
        let length = (line as NSString).length
        #expect(spans.contains(Span(0, length, .heading(level: level))))
        #expect(spans.contains(Span(0, level + 1, .syntax)))
    }

    @Test func fourHashesAndMissingSpaceAreNotHeadings() {
        let four = style("#### Too deep")
        let tight = style("#NoSpace")
        #expect(!four.contains { if case .heading = $0.style { true } else { false } })
        #expect(tight.isEmpty)
    }

    @Test func headingContentIsStillParsedInline() {
        let spans = style("# A **big** deal")
        #expect(spans.contains(Span(6, 3, .bold)))
    }
}

struct MarkdownStylerInlineTests {
    @Test func bold() {
        let spans = style("a **b** c")
        #expect(spans.contains(Span(4, 1, .bold)))
        #expect(spans.contains(Span(2, 2, .syntax)))
        #expect(spans.contains(Span(5, 2, .syntax)))
    }

    @Test func underscoreBold() {
        let spans = style("__b__")
        #expect(spans.contains(Span(2, 1, .bold)))
    }

    @Test func italicStarAndUnderscore() {
        let star = style("an *it* x")
        let underscore = style("an _it_ x")
        #expect(star.contains(Span(4, 2, .italic)))
        #expect(underscore.contains(Span(4, 2, .italic)))
    }

    @Test func boldIsNotAlsoItalic() {
        let spans = style("**b**")
        #expect(!spans.contains { $0.style == .italic })
    }

    @Test func italicInsideBold() {
        let spans = style("**a *b* c**")
        #expect(spans.contains(Span(2, 7, .bold)))
        #expect(spans.contains(Span(5, 1, .italic)))
    }

    @Test func snakeCaseIsNotItalic() {
        let spans = style("call my_func_name now")
        #expect(spans.isEmpty)
    }

    @Test func strikethrough() {
        let spans = style("~~gone~~")
        #expect(spans.contains(Span(2, 4, .strikethrough)))
        #expect(spans.contains(Span(0, 2, .syntax)))
        #expect(spans.contains(Span(6, 2, .syntax)))
    }

    @Test func inlineCodeHidesEmphasis() {
        let spans = style("use `a*b*c` here")
        #expect(spans.contains(Span(5, 5, .inlineCode)))
        #expect(spans.contains(Span(4, 1, .syntax)))
        #expect(spans.contains(Span(10, 1, .syntax)))
        #expect(!spans.contains { $0.style == .italic })
    }

    @Test func doubleBacktickCodeSpan() {
        let spans = style("``a ` b``")
        #expect(spans.contains(Span(2, 5, .inlineCode)))
    }

    @Test func link() {
        let line = "see [Apple](https://apple.com) now"
        let spans = style(line)
        #expect(spans.contains(Span(5, 5, .link(url: "https://apple.com"))))
        #expect(spans.contains(Span(4, 1, .syntax)))
        #expect(spans.contains(Span(10, 20, .syntax)))
    }

    @Test func underscoresInsideLinkURLAreNotItalic() {
        let spans = style("[x](https://a.com/_b_)")
        #expect(!spans.contains { $0.style == .italic })
    }

    @Test(arguments: ["**open", "*open", "~~open", "`open", "[text](", "__x", "** spaced **"])
    func unclosedOrInvalidMarkersStayPlain(line: String) {
        let spans = style(line)
        #expect(spans.isEmpty)
    }

    @Test func escapedMarkersAreLiteral() {
        let spans = style(#"\*not italic\*"#)
        #expect(!spans.contains { $0.style == .italic })
        #expect(spans.contains(Span(0, 1, .syntax)))
        #expect(spans.contains(Span(12, 1, .syntax)))
    }

    @Test func escapedBacktickDoesNotOpenCode() {
        let spans = style(#"a \` b ` c"#)
        #expect(!spans.contains { $0.style == .inlineCode })
    }

    @Test func emojiUseUTF16Offsets() {
        let spans = style("👍 **b**")
        // 👍 is two UTF-16 units, then a space.
        #expect(spans.contains(Span(5, 1, .bold)))
    }
}

struct MarkdownStylerBlockTests {
    @Test(arguments: ["- item", "* item", "+ item"])
    func bulletLists(line: String) {
        let spans = style(line)
        #expect(spans.contains(Span(0, 1, .listMarker)))
    }

    @Test func orderedListAndIndent() {
        let spans = style("  12. item")
        #expect(spans.contains(Span(2, 3, .listMarker)))
    }

    @Test func horizontalRuleIsNotAList() {
        let spans = style("---")
        #expect(spans.isEmpty)
    }

    @Test func uncheckedCheckbox() {
        let spans = style("- [ ] task")
        #expect(spans.contains(Span(2, 3, .checkbox(checked: false))))
        #expect(!spans.contains { $0.style == .checkedItem })
    }

    @Test func checkedCheckboxDimsAndStrikesTheText() {
        let spans = style("- [x] done")
        #expect(spans.contains(Span(2, 3, .checkbox(checked: true))))
        #expect(spans.contains(Span(6, 4, .checkedItem)))
        let upper = style("- [X] done")
        #expect(upper.contains(Span(2, 3, .checkbox(checked: true))))
    }

    @Test func orderedListHasNoCheckbox() {
        let spans = style("1. [ ] x")
        #expect(!spans.contains { if case .checkbox = $0.style { true } else { false } })
    }

    @Test func quote() {
        let spans = style("> wise words")
        #expect(spans.contains(Span(0, 12, .quote)))
        #expect(spans.contains(Span(0, 2, .syntax)))
    }

    @Test func emptyLine() {
        let spans = style("")
        #expect(spans.isEmpty)
    }
}

struct MarkdownStylerFenceTests {
    @Test func fenceKinds() {
        let open = S.fenceKind(of: "```swift", enteringFence: false)
        let inside = S.fenceKind(of: "let x = 1", enteringFence: true)
        let close = S.fenceKind(of: "```", enteringFence: true)
        let plain = S.fenceKind(of: "text", enteringFence: false)
        #expect(open == .open)
        #expect(inside == .inside)
        #expect(close == .close)
        #expect(plain == .none)
    }

    @Test func codeBlockLinesAreNotParsedInline() {
        let spans = S.styleLine("# not a **heading**", fence: .inside)
        #expect(spans == [Span(0, 19, .codeBlock)])
    }

    @Test func fenceLinesAreDimmedCode() {
        let spans = S.styleLine("```js", fence: .open)
        #expect(spans == [Span(0, 5, .codeBlock), Span(0, 5, .syntax)])
    }

    @Test func fullDocumentFenceStates() {
        let source = StringSource.styled("a\n```\ncode\n```\nb")
        // Unwrap first: in an array of optionals, `.none` would mean nil.
        let kinds = [0, 2, 6, 11, 15].compactMap { source.stored[$0] }
        #expect(kinds == [MarkdownStyler.FenceKind.none, .open, .inside, .close, .none])
    }
}

struct MarkdownStylerIncrementalTests {
    @Test func typingInALineRestylesOnlyThatLine() {
        let (edited, range) = StringSource.styled("one\ntwo\nthree\nfour")
            .replacing(NSRange(location: 7, length: 0), with: "X") // "two" -> "twoX"
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.map(\.range) == [NSRange(location: 4, length: 5)])
    }

    @Test func splittingALineRestylesBothHalves() {
        let (edited, range) = StringSource.styled("# headtail\nnext")
            .replacing(NSRange(location: 6, length: 0), with: "\n")
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.count == 2)
        #expect(plan.last?.spans.isEmpty == true) // "tail" is no longer a heading
    }

    @Test func joiningLinesRestylesTheMergedLine() {
        let (edited, range) = StringSource.styled("# head\ntail\nnext")
            .replacing(NSRange(location: 6, length: 1), with: "") // delete the newline
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.count == 1)
        #expect(plan.first?.spans.contains(Span(0, 10, .heading(level: 1))) == true)
    }

    @Test func openingAFenceRestylesUntilTheEnd() {
        let (edited, range) = StringSource.styled("a\nb\nc\nd")
            .replacing(NSRange(location: 0, length: 1), with: "```")
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.map(\.fence) == [.open, .inside, .inside, .inside])
    }

    @Test func closingAFenceEarlyRestylesTheLinesWhoseStateChanged() {
        // ``` / x / y / ``` / after / more: turning "x" into "```" closes the block early,
        // so y becomes plain, the old closing fence becomes an opener, and so on.
        let (edited, range) = StringSource.styled("```\nx\ny\n```\nafter\nmore")
            .replacing(NSRange(location: 4, length: 1), with: "```")
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.map(\.fence) == [.close, .none, .open, .inside, .inside])
    }

    @Test func stopsAsSoonAsTheFenceStateAgrees() {
        let (edited, range) = StringSource.styled("a\n```\nb\n```\nc")
            .replacing(NSRange(location: 1, length: 0), with: "!")
        let plan = S.restylePlan(edited, edited: range)
        #expect(plan.count == 1)
    }

    @Test func removingAFenceRestylesTheFormerBlock() {
        let (edited, range) = StringSource.styled("```\n# x\n```\nafter")
            .replacing(NSRange(location: 0, length: 3), with: "")
        let plan = S.restylePlan(edited, edited: range)
        // "" (plain), "# x" (now a heading), "```" (now an opener), "after" (now inside)
        #expect(plan.map(\.fence) == [.none, .none, .open, .inside])
        #expect(plan[1].spans.contains(Span(0, 3, .heading(level: 1))))
    }

    @Test func editAfterAFenceUsesTheStoredStateOfThePreviousLine() {
        let source = StringSource.styled("```\ncode\nmore")
        var edited = source
        edited.text = "```\ncode\nmore!" as NSString
        let plan = S.restylePlan(edited, edited: NSRange(location: 13, length: 1))
        #expect(plan.map(\.fence) == [.inside])
    }

    @Test func fiveThousandLinesStyleQuicklyAndTypingTouchesOneLine() {
        let block = """
        # Heading with **bold**
        - [ ] a task with `code` and a [link](https://example.com)
        > a quote with *italic* and ~~strike~~
        ```
        let x = 1
        ```
        plain text line number one
        1. ordered item
        - [x] done item
        another _plain_ line
        """
        let document = Array(repeating: block, count: 500).joined(separator: "\n")
        let lineCount = document.split(separator: "\n", omittingEmptySubsequences: false).count
        #expect(lineCount == 5000)

        let clock = ContinuousClock()
        var source = StringSource(text: document as NSString)
        var plan: [MarkdownStyler.Paragraph] = []
        let full = clock.measure {
            plan = S.restylePlan(source, edited: NSRange(location: 0, length: source.text.length))
        }
        #expect(plan.count == 5000)
        // Generous bound for a Debug build on CI; the full pass only runs on load.
        #expect(full < .seconds(3))

        for paragraph in plan { source.stored[paragraph.range.location] = paragraph.fence }
        // Type one character into a plain line in the middle of the document.
        let ns = document as NSString
        let target = ns.range(of: "plain text line", range: NSRange(location: ns.length / 2, length: ns.length / 2))
        let (edited, range) = source.replacing(NSRange(location: target.location + 5, length: 0), with: "x")
        var single: [MarkdownStyler.Paragraph] = []
        let keystroke = clock.measure {
            single = S.restylePlan(edited, edited: range)
        }
        #expect(single.count == 1)
        #expect(keystroke < .milliseconds(5))
    }
}

struct MarkdownListEditingTests {
    @Test func continuesBulletLists() {
        let result = S.listContinuation(for: "- milk")
        #expect(result == .continueList(prefix: "- ", currentPrefixLength: 2))
    }

    @Test func continuesNumberedListsWithTheNextNumber() {
        let result = S.listContinuation(for: "  9. nine")
        #expect(result == .continueList(prefix: "  10. ", currentPrefixLength: 5))
    }

    @Test func continuesCheckboxesUnchecked() {
        let result = S.listContinuation(for: "- [x] done")
        #expect(result == .continueList(prefix: "- [ ] ", currentPrefixLength: 6))
    }

    @Test func emptyItemEndsTheList() {
        let bullet = S.listContinuation(for: "- ")
        let box = S.listContinuation(for: "- [ ] ")
        let numbered = S.listContinuation(for: "3. ")
        #expect(bullet == .endList)
        #expect(box == .endList)
        #expect(numbered == .endList)
    }

    @Test func nonListLines() {
        let result = S.listContinuation(for: "just text")
        #expect(result == .notAList)
    }

    @Test func indentAndOutdent() {
        let indented = S.indented("- a")
        let notList = S.indented("text")
        let outTab = S.outdented("\t- a")
        let outSpaces = S.outdented("      - a")
        let atRoot = S.outdented("- a")
        let plainTab = S.outdented("\ttext")
        let plainSpaces = S.outdented("  text")
        let plainRoot = S.outdented("text")
        #expect(indented == "\t- a")
        #expect(notList == nil)
        #expect(outTab == "- a")
        #expect(outSpaces == "  - a")
        #expect(atRoot == nil)
        #expect(plainTab == "text")
        #expect(plainSpaces == "text")
        #expect(plainRoot == nil)
    }
}
