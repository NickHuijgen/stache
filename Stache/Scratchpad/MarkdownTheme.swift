import AppKit

extension NSAttributedString.Key {
    /// `MarkdownStyler.FenceKind.rawValue` of the paragraph (drives incremental restyling).
    static let stacheFence = NSAttributedString.Key("app.stache.fence")
    /// Marks the `[ ]` / `[x]` of a task item; clicking it toggles.
    static let stacheCheckbox = NSAttributedString.Key("app.stache.checkbox")
    /// URL string of a markdown link; ⌘-click opens it. (Not `.link`, which would open on a plain click.)
    static let stacheLink = NSAttributedString.Key("app.stache.link")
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
        case .syntax, .listMarker:
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: r)
        case .checkbox:
            storage.addAttributes([.foregroundColor: NSColor.secondaryLabelColor, .stacheCheckbox: true,
                                   .cursor: NSCursor.pointingHand], range: r)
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
