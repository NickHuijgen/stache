import AppKit

extension NSAttributedString.Key {
    /// `MarkdownStyler.FenceKind.rawValue` of the paragraph (drives incremental restyling).
    static let stacheFence = NSAttributedString.Key("app.stache.fence")
    /// On each hidden character of a task item's `- [ ]`: the offset (Int) from that character to
    /// the `[`. Clicking anywhere on the drawn box finds the `[ ]` to toggle (decision 051).
    static let stacheCheckbox = NSAttributedString.Key("app.stache.checkbox")
    /// `ListMarker` raw value on a hidden list marker (`-`, `*`, `+`): what `MarkerLayoutFragment`
    /// draws in its place.
    static let stacheMarker = NSAttributedString.Key("app.stache.marker")
    /// URL string of a markdown link; ⌘-click opens it. (Not `.link`, which would open on a plain click.)
    static let stacheLink = NSAttributedString.Key("app.stache.link")
}

/// What the editor draws in place of a hidden list marker, as on the markdown help card (decision 051).
enum ListMarker: String {
    case bullet, box, checkedBox
}

/// Turns `MarkdownStyler` spans into text attributes.
@MainActor
enum MarkdownTheme {
    private static let headingScale: [CGFloat] = [1.6, 1.35, 1.15]

    /// Font size from Settings. Fonts are cached and rebuilt only when the size changes,
    /// so per-keystroke styling never creates fonts.
    private(set) static var fontSize = CGFloat(AppSettings.scratchpadFontSize())
    private(set) static var baseFont = NSFont.systemFont(ofSize: fontSize)
    private(set) static var monoFont = makeMonoFont(fontSize)
    private static var headingFonts = makeHeadingFonts(fontSize)

    /// Re-reads the font size setting. Returns `true` if it changed (the caller then restyles).
    @discardableResult
    static func reloadFontSize() -> Bool {
        let size = CGFloat(AppSettings.scratchpadFontSize())
        guard size != fontSize else { return false }
        fontSize = size
        baseFont = NSFont.systemFont(ofSize: size)
        monoFont = makeMonoFont(size)
        headingFonts = makeHeadingFonts(size)
        return true
    }

    private static func makeMonoFont(_ size: CGFloat) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: (size * 0.93).rounded(), weight: .regular)
    }

    private static func makeHeadingFonts(_ size: CGFloat) -> [NSFont] {
        headingScale.map { NSFont.systemFont(ofSize: (size * $0).rounded(), weight: .bold) }
    }

    static let paragraphStyle: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        return style
    }()

    static var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: baseFont, .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraphStyle]
    }

    private static var codeBackground: NSColor { NSColor.quaternaryLabelColor.withAlphaComponent(0.12) }

    /// Resets the paragraph to base attributes, then applies its spans.
    static func apply(_ paragraph: MarkdownStyler.Paragraph, to storage: NSTextStorage) {
        let range = paragraph.range
        guard NSMaxRange(range) <= storage.length else { return }
        storage.setAttributes(baseAttributes, range: range)
        storage.addAttribute(.stacheFence, value: paragraph.fence.rawValue, range: range)

        // Syntax dimming last, so it wins over colours set by other styles.
        let ordered = paragraph.spans.filter { !$0.style.isSyntax } + paragraph.spans.filter { $0.style.isSyntax }
        for span in ordered {
            let r = NSRange(location: range.location + span.range.location, length: span.range.length)
            guard r.length > 0, NSMaxRange(r) <= storage.length else { continue }
            apply(span.style, to: r, in: storage)
        }
        applyListMarker(paragraph, to: storage)
    }

    /// Width of the box `MarkerLayoutFragment` draws for a checkbox in `font`.
    static func checkboxWidth(for font: NSFont) -> CGFloat {
        if let cached = checkboxWidths[font.pointSize] { return cached }
        let width = MarkerLayoutFragment.checkboxImage(checked: false, font: font)?.size.width ?? font.pointSize
        checkboxWidths[font.pointSize] = width
        return width
    }

    private static var checkboxWidths: [CGFloat: CGFloat] = [:]

    /// Bullet markers and checkboxes are hidden and drawn as on the help card: `- item` as a dot,
    /// `- [ ]` / `- [x]` as one box. The text itself stays plain markdown. Numbers stay as typed.
    private static func applyListMarker(_ paragraph: MarkdownStyler.Paragraph, to storage: NSTextStorage) {
        let start = paragraph.range.location
        guard let marker = paragraph.spans.first(where: { $0.style == .listMarker }) else { return }
        let markerRange = NSRange(location: start + marker.range.location, length: marker.range.length)
        guard NSMaxRange(markerRange) <= storage.length else { return }
        let text = storage.string as NSString
        guard markerRange.length == 1, "-*+".contains(text.substring(with: markerRange)) else { return }

        let hidden = NSColor.clear
        if let box = paragraph.spans.first(where: { if case .checkbox = $0.style { true } else { false } }),
           case .checkbox(let checked) = box.style {
            let bracket = start + box.range.location
            let covered = NSRange(location: markerRange.location, length: bracket + box.range.length - markerRange.location)
            guard NSMaxRange(covered) <= storage.length else { return }
            storage.addAttributes([.foregroundColor: hidden, .cursor: NSCursor.pointingHand], range: covered)
            for index in covered.location..<NSMaxRange(covered) {
                storage.addAttribute(.stacheCheckbox, value: bracket - index, range: NSRange(location: index, length: 1))
            }
            storage.addAttribute(.stacheMarker, value: (checked ? ListMarker.checkedBox : .box).rawValue, range: markerRange)
            // Squeeze (or widen) the hidden `- [ ]` to the drawn box, so the item's text starts just
            // after it, at the same place for `[ ]` and `[x]`.
            let font = storage.attribute(.font, at: covered.location, effectiveRange: nil) as? NSFont ?? baseFont
            let width = (text.substring(with: covered) as NSString).size(withAttributes: [.font: font]).width
            storage.addAttribute(.kern, value: checkboxWidth(for: font) - width,
                                 range: NSRange(location: NSMaxRange(covered) - 1, length: 1))
        } else {
            storage.addAttributes([.foregroundColor: hidden, .stacheMarker: ListMarker.bullet.rawValue], range: markerRange)
        }
    }

    private static func apply(_ style: MarkdownStyler.Style, to r: NSRange, in storage: NSTextStorage) {
        switch style {
        case .heading(let level):
            storage.addAttribute(.font, value: headingFonts[min(max(level, 1), 3) - 1], range: r)
        case .bold:
            convert(r, in: storage, trait: .boldFontMask)
        case .italic:
            convert(r, in: storage, trait: .italicFontMask)
        case .strikethrough:
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: r)
        case .inlineCode, .codeBlock:
            storage.addAttributes([.font: monoFont, .backgroundColor: codeBackground], range: r)
        case .syntax:
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: r)
        case .listMarker, .checkbox:
            break // drawn by applyListMarker: numbers in the text colour, as on the help card

        case .checkedItem:
            storage.addAttributes([.foregroundColor: NSColor.secondaryLabelColor,
                                   .strikethroughStyle: NSUnderlineStyle.single.rawValue], range: r)
        case .quote:
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: r)
            convert(r, in: storage, trait: .italicFontMask)
        case .link(let url):
            storage.addAttributes([.foregroundColor: NSColor.linkColor,
                                   .underlineStyle: NSUnderlineStyle.single.rawValue,
                                   .stacheLink: url], range: r)
        }
    }

    private static func convert(_ r: NSRange, in storage: NSTextStorage, trait: NSFontTraitMask) {
        storage.enumerateAttribute(.font, in: r) { value, subrange, _ in
            let font = (value as? NSFont) ?? baseFont
            storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: subrange)
        }
    }
}

/// `MarkdownStyler.LineSource` over a text storage, reading the stored fence attribute.
struct TextStorageLineSource: MarkdownStyler.LineSource {
    let storage: NSTextStorage
    var text: NSString { storage.string as NSString }

    func storedFenceKind(at location: Int) -> MarkdownStyler.FenceKind? {
        guard location < storage.length,
              let raw = storage.attribute(.stacheFence, at: location, effectiveRange: nil) as? Int
        else { return nil }
        return MarkdownStyler.FenceKind(rawValue: raw)
    }
}
