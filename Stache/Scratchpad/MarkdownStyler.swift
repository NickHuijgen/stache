import Foundation

/// Line-based markdown styler. Pure functions only: given text, it returns *what* to style
/// as ranges (UTF-16 offsets, like `NSString`/`NSRange`). Turning styles into fonts and
/// colours happens in `MarkdownTheme`, and wiring to the text view in `MarkdownTextView`.
///
/// Supported (SPEC §6.2): `#`–`###` headings, `**bold**`/`__bold__`, `*italic*`/`_italic_`,
/// `~~strike~~`, `` `code` ``, fenced ``` blocks, `-`/`*`/`+`/`1.` lists, `- [ ]`/`- [x]`
/// checkboxes, `> quotes`, `[text](url)` links, and backslash escapes.
enum MarkdownStyler {

    // MARK: - Types

    enum Style: Equatable, Sendable {
        case heading(level: Int)
        case bold
        case italic
        case strikethrough
        case inlineCode
        /// A line inside (or opening/closing) a fenced code block.
        case codeBlock
        /// Markdown syntax characters: shown, but dimmed.
        case syntax
        case listMarker
        /// The `[ ]` / `[x]` of a task item. Clicking it toggles.
        case checkbox(checked: Bool)
        /// The text of a checked task item (dimmed and struck through).
        case checkedItem
        case quote
        case link(url: String)

        var isSyntax: Bool { self == .syntax }
    }

    struct Span: Equatable, Sendable {
        /// Range relative to the start of the line.
        var range: NSRange
        var style: Style

        init(_ location: Int, _ length: Int, _ style: Style) {
            range = NSRange(location: location, length: length)
            self.style = style
        }

        init(_ range: NSRange, _ style: Style) {
            self.range = range
            self.style = style
        }
    }

    /// Where a line sits relative to fenced code blocks. Stored on the text so that an
    /// edit can find the fence state at its first line without rescanning the document.
    enum FenceKind: Int, Sendable {
        case none = 0
        /// The opening ``` line.
        case open = 1
        /// A line between the fences.
        case inside = 2
        /// The closing ``` line.
        case close = 3

        /// Is the *next* line inside a fence?
        var exitsInFence: Bool { self == .open || self == .inside }
        /// Was this line reached from inside a fence?
        var entersInFence: Bool { self == .inside || self == .close }
    }

    /// The styling of one paragraph (line), as produced by `restylePlan`.
    struct Paragraph: Equatable, Sendable {
        /// Full paragraph range in the document, including its line terminator.
        var range: NSRange
        var fence: FenceKind
        /// Spans relative to `range.location`.
        var spans: [Span]
    }

    // MARK: - Fences

    static func fenceKind(of line: String, enteringFence: Bool) -> FenceKind {
        let isFence = matches(fenceRegex, line)
        if enteringFence { return isFence ? .close : .inside }
        return isFence ? .open : .none
    }

    // MARK: - Lines

    /// Styles one line (without its terminator).
    static func styleLine(_ line: String, fence: FenceKind) -> [Span] {
        let ns = line as NSString
        let length = ns.length
        guard length > 0 else { return [] }

        switch fence {
        case .open, .close:
            return [Span(0, length, .codeBlock), Span(0, length, .syntax)]
        case .inside:
            return [Span(0, length, .codeBlock)]
        case .none:
            break
        }

        var spans: [Span] = []
        var contentStart = 0
        let full = NSRange(location: 0, length: length)

        if let m = headingRegex.firstMatch(in: line, range: full) {
            let level = m.range(at: 1).length
            spans.append(Span(full, .heading(level: level)))
            spans.append(Span(m.range, .syntax))
            contentStart = NSMaxRange(m.range)
        } else if let m = quoteRegex.firstMatch(in: line, range: full) {
            spans.append(Span(full, .quote))
            spans.append(Span(m.range, .syntax))
            contentStart = NSMaxRange(m.range)
        } else if let m = listRegex.firstMatch(in: line, range: full) {
            spans.append(Span(m.range(at: 2), .listMarker))
            contentStart = NSMaxRange(m.range)
            let isBullet = m.range(at: 3).location == NSNotFound
            if isBullet,
               let box = checkboxRegex.firstMatch(
                   in: line, options: .anchored,
                   range: NSRange(location: contentStart, length: length - contentStart)
               ) {
                let boxRange = box.range(at: 1)
                let mark = ns.substring(with: NSRange(location: boxRange.location + 1, length: 1))
                let checked = mark == "x" || mark == "X"
                spans.append(Span(boxRange, .checkbox(checked: checked)))
                contentStart = NSMaxRange(box.range)
                if checked, contentStart < length {
                    spans.append(Span(contentStart, length - contentStart, .checkedItem))
                }
            }
        }

        spans += inlineSpans(line, from: contentStart)
        return spans
    }

    /// Inline constructs in `line` from `start` to the end.
    static func inlineSpans(_ line: String, from start: Int) -> [Span] {
        let ns = line as NSString
        let length = ns.length
        guard start < length else { return [] }
        var spans: [Span] = []
        // Masked copy: escaped characters, code spans and link syntax are blanked out
        // (same UTF-16 length) so emphasis never matches inside them.
        let mask = NSMutableString(string: line)
        let blank = "\u{1}"
        func blankOut(_ r: NSRange) {
            mask.replaceCharacters(in: r, with: String(repeating: blank, count: r.length))
        }
        var region: NSRange { NSRange(location: start, length: length - start) }

        for m in escapeRegex.matches(in: line, range: region) {
            spans.append(Span(m.range.location, 1, .syntax))
            blankOut(m.range)
        }

        for m in codeSpanRegex.matches(in: mask as String, range: region) {
            let delimiter = m.range(at: 1).length
            spans.append(Span(m.range(at: 2), .inlineCode))
            spans.append(Span(m.range.location, delimiter, .syntax))
            spans.append(Span(NSMaxRange(m.range) - delimiter, delimiter, .syntax))
            blankOut(m.range)
        }

        for m in linkRegex.matches(in: mask as String, range: region) {
            let text = m.range(at: 1)
            let url = ns.substring(with: m.range(at: 2))
            spans.append(Span(text, .link(url: url)))
            spans.append(Span(m.range.location, 1, .syntax))                       // [
            let tail = NSRange(location: NSMaxRange(text), length: NSMaxRange(m.range) - NSMaxRange(text))
            spans.append(Span(tail, .syntax))                                      // ](url)
            blankOut(NSRange(location: m.range.location, length: 1))
            blankOut(tail)
        }

        let masked = mask as String
        for (regex, style, delimiter) in emphasisRules {
            for m in regex.matches(in: masked, range: region) {
                let d = delimiter ?? m.range(at: 1).length
                spans.append(Span(m.range.location + d, m.range.length - 2 * d, style))
                spans.append(Span(m.range.location, d, .syntax))
                spans.append(Span(NSMaxRange(m.range) - d, d, .syntax))
            }
        }
        return spans
    }

    // MARK: - Incremental restyling

    /// Read access to the document being styled. `NSTextStorage` conforms via a small
    /// wrapper in the app; tests use a plain string.
    protocol LineSource {
        var text: NSString { get }
        /// The fence kind stored on the paragraph starting at `location`, if any.
        func storedFenceKind(at location: Int) -> FenceKind?
    }

    /// Which paragraphs to (re)style after the characters in `edited` changed, and how.
    ///
    /// Starts at the first edited paragraph (fence state taken from the paragraph before it),
    /// styles every paragraph the edit touched, then keeps going only while the fence state
    /// differs from what the following paragraph has stored. So typing in a long document
    /// re-styles one line; opening or closing a ``` fence re-styles up to the matching fence.
    static func restylePlan(_ source: some LineSource, edited: NSRange) -> [Paragraph] {
        let text = source.text
        let length = text.length
        guard length > 0 else { return [] }

        var location = text.paragraphRange(for: NSRange(location: min(edited.location, length), length: 0)).location
        let editEnd = min(NSMaxRange(edited), length)

        var entering = false
        if location > 0 {
            let previous = text.paragraphRange(for: NSRange(location: location - 1, length: 0))
            entering = source.storedFenceKind(at: previous.location)?.exitsInFence ?? false
        }

        var plan: [Paragraph] = []
        while location < length {
            let paragraph = text.paragraphRange(for: NSRange(location: location, length: 0))
            let line = text.substring(with: contentRange(of: paragraph, in: text))
            let kind = fenceKind(of: line, enteringFence: entering)
            plan.append(Paragraph(range: paragraph, fence: kind, spans: styleLine(line, fence: kind)))
            entering = kind.exitsInFence

            let next = NSMaxRange(paragraph)
            guard next < length, next > location else { break }
            // Past the edit: stop once the stored state of the next line agrees with ours.
            if next > editEnd, let stored = source.storedFenceKind(at: next), stored.entersInFence == entering {
                break
            }
            location = next
        }
        return plan
    }

    /// Paragraph range without its line terminator.
    static func contentRange(of paragraph: NSRange, in text: NSString) -> NSRange {
        var end = NSMaxRange(paragraph)
        while end > paragraph.location {
            let c = text.character(at: end - 1)
            guard c == 0x0A || c == 0x0D || c == 0x2029 || c == 0x2028 else { break }
            end -= 1
        }
        return NSRange(location: paragraph.location, length: end - paragraph.location)
    }

    // MARK: - List editing helpers

    enum ListContinuation: Equatable, Sendable {
        case notAList
        /// Return should insert a newline followed by `prefix`. `currentPrefixLength` is the
        /// length of this line's own prefix (the cursor must be after it to continue).
        case continueList(prefix: String, currentPrefixLength: Int)
        /// The item is empty: Return removes its prefix and ends the list.
        case endList
    }

    static func listContinuation(for line: String) -> ListContinuation {
        let ns = line as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard let m = listRegex.firstMatch(in: line, range: full) else { return .notAList }
        var prefixEnd = NSMaxRange(m.range)
        let indent = ns.substring(with: m.range(at: 1))
        let spacing = ns.substring(with: m.range(at: 4))
        var marker = ns.substring(with: m.range(at: 2))
        if m.range(at: 3).location != NSNotFound, let number = Int(ns.substring(with: m.range(at: 3))) {
            marker = "\(number + 1)" + ns.substring(with: NSRange(location: NSMaxRange(m.range(at: 3)), length: 1))
        }
        var prefix = indent + marker + spacing
        if m.range(at: 3).location == NSNotFound,
           let box = checkboxRegex.firstMatch(
               in: line, options: .anchored,
               range: NSRange(location: prefixEnd, length: ns.length - prefixEnd)
           ) {
            prefix += "[ ]" + ns.substring(with: NSRange(location: NSMaxRange(box.range(at: 1)),
                                                         length: NSMaxRange(box.range) - NSMaxRange(box.range(at: 1))))
            prefixEnd = NSMaxRange(box.range)
        }
        let rest = ns.substring(from: prefixEnd)
        if rest.trimmingCharacters(in: .whitespaces).isEmpty { return .endList }
        return .continueList(prefix: prefix, currentPrefixLength: prefixEnd)
    }

    static func isListItem(_ line: String) -> Bool {
        matches(listRegex, line)
    }

    /// List item indented one level (a tab), or nil if the line is not a list item.
    static func indented(_ line: String) -> String? {
        isListItem(line) ? "\t" + line : nil
    }

    /// List item outdented one level (one leading tab, or up to four spaces), or nil if
    /// the line is not a list item or has no indentation.
    static func outdented(_ line: String) -> String? {
        guard isListItem(line) else { return nil }
        if line.hasPrefix("\t") { return String(line.dropFirst()) }
        let spaces = line.prefix(while: { $0 == " " }).count
        guard spaces > 0 else { return nil }
        return String(line.dropFirst(min(spaces, 4)))
    }

    // MARK: - Regexes

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Patterns are constants; a failure is a programming error caught by the tests.
        try! NSRegularExpression(pattern: pattern)
    }

    private static func matches(_ regex: NSRegularExpression, _ line: String) -> Bool {
        regex.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil
    }

    private static let fenceRegex = regex(#"^ {0,3}```"#)
    private static let headingRegex = regex(#"^(#{1,3})[ \t]+"#)
    private static let quoteRegex = regex(#"^ {0,3}>[ \t]?"#)
    /// 1: indent, 2: marker, 3: number (ordered only), 4: spacing.
    private static let listRegex = regex(#"^([ \t]*)([-*+]|(\d{1,9})[.)])([ \t]+)"#)
    /// 1: the `[ ]` / `[x]` box.
    private static let checkboxRegex = regex(#"(\[[ xX]\])(?:[ \t]+|$)"#)
    private static let escapeRegex = regex(#"\\[\\`*_{}\[\]()#+\-.!~>|]"#)
    /// 1: backtick run, 2: content.
    private static let codeSpanRegex = regex(#"(`+)(?!`)(.+?)(?<!`)\1(?!`)"#)
    /// 1: text, 2: url.
    private static let linkRegex = regex(#"\[([^\]]+)\]\(([^)\s]+)\)"#)

    /// (regex, style, fixed delimiter length or nil to use capture group 1's length)
    private static let emphasisRules: [(NSRegularExpression, Style, Int?)] = [
        (regex(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#), .bold, nil),
        (regex(#"~~(?=\S)(.+?)(?<=\S)~~"#), .strikethrough, 2),
        (regex(#"(?<![*\\])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?!\*)"#), .italic, 1),
        (regex(#"(?<![_\w])_(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\w])"#), .italic, 1),
    ]
}
