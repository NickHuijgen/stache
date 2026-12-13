import Foundation

/// Text helpers for notes (decision 036): the sidebar preview line, and the one-time move of
/// a leading `# heading` into a note's title.
enum NoteSummary {
    /// UTF-16 units read from the start of a note for its preview.
    static let scanLimit = 2_000
    static let previewLimit = 120

    /// The first non-blank line, as plain text. Only reads the start of the text, so it is
    /// cheap enough to run per keystroke.
    static func preview(of text: String) -> String {
        preview(of: text as NSString)
    }

    static func preview(of text: NSString) -> String {
        // Always a bounded copy: `text` may be the editor's whole (mutable) storage.
        let head = text.substring(to: min(text.length, scanLimit))
        return head.components(separatedBy: .newlines).lazy.map(previewText).first { !$0.isEmpty } ?? ""
    }

    /// A line as plain preview text: block markers (quote, list, checkbox, heading) and inline
    /// markers removed, whitespace collapsed, capped at `previewLimit` characters.
    static func previewText(_ line: String) -> String {
        var text = Substring(line.trimmingCharacters(in: .whitespaces))
        while true {
            if text.hasPrefix(">") {
                text = text.dropFirst().drop { $0 == " " }
            } else if let marker = text.prefixMatch(of: /(?:[-*+]|\d{1,9}[.)])\s+/) {
                text = text[marker.range.upperBound...]
            } else if let box = text.prefixMatch(of: /\[[ xX]\]\s*/) {
                text = text[box.range.upperBound...]
            } else if let heading = text.prefixMatch(of: /#{1,6}(?:\s+|$)/) {
                text = text[heading.range.upperBound...]
            } else {
                break
            }
        }
        if text.hasPrefix("```") || text.hasPrefix("~~~") { return "" } // code fence line
        let collapsed = inlineText(String(text))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return String(collapsed.prefix(previewLimit))
    }

    /// Inline markdown reduced to its text: `[label](url)` → `label`; `**`, `__`, `~~`, `` ` `` removed.
    static func inlineText(_ text: String) -> String {
        var result = text.replacing(/\[([^\]]*)\]\([^)]*\)/) { String($0.output.1) }
        for marker in ["**", "__", "~~", "`"] {
            result = result.replacingOccurrences(of: marker, with: "")
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    /// The text of an ATX heading line (`#` to `######`), or nil if it isn't one or is empty.
    static func headingText(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let level = trimmed.prefix { $0 == "#" }.count
        guard (1...6).contains(level) else { return nil }
        let next = trimmed.dropFirst(level).first
        guard next == nil || next == " " || next == "\t" else { return nil }
        var content = trimmed.dropFirst(level).trimmingCharacters(in: .whitespaces)
        // Optional closing sequence: `# Title ##`, or a heading that is only hashes.
        if let closing = content.range(of: #"(^|\s+)#+$"#, options: .regularExpression) {
            content.removeSubrange(closing)
        }
        let text = inlineText(content)
        return text.isEmpty ? nil : text
    }

    /// Notes from before titles were a separate field (or added in Finder) may start with a
    /// heading. That heading becomes the title and is removed from the body, together with the
    /// blank lines after it. Nil when the first non-blank line isn't a heading.
    static func splitLeadingHeading(_ text: String) -> (title: String, body: String)? {
        var lines = text.components(separatedBy: "\n")
        guard let first = lines.firstIndex(where: { !$0.allSatisfy(\.isWhitespace) }),
              let title = headingText(lines[first])
        else { return nil }
        lines.removeSubrange(0...first)
        while let line = lines.first, line.allSatisfy(\.isWhitespace) {
            lines.removeFirst()
        }
        return (title, lines.joined(separator: "\n"))
    }

    /// A title as stored: a single line.
    static func cleanTitle(_ title: String) -> String {
        title.components(separatedBy: .newlines).joined(separator: " ")
    }
}
