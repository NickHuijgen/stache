import AppKit

/// Gives paragraphs that hold a hidden list marker (`.stacheMarker`, set by `MarkdownTheme`) a
/// layout fragment that draws the marker as on the markdown help card: a dot, or a box (decision 051).
/// Other paragraphs get the standard fragment, so plain text costs nothing extra.
final class MarkerLayout: NSObject, NSTextLayoutManagerDelegate {
    func textLayoutManager(
        _ textLayoutManager: NSTextLayoutManager,
        textLayoutFragmentFor location: any NSTextLocation,
        in textElement: NSTextElement
    ) -> NSTextLayoutFragment {
        let range = textElement.elementRange
        if let paragraph = textElement as? NSTextParagraph, MarkerLayoutFragment.hasMarker(paragraph.attributedString) {
            return MarkerLayoutFragment(textElement: textElement, range: range)
        }
        return NSTextLayoutFragment(textElement: textElement, range: range)
    }
}

/// Draws the paragraph, then the list marker over the hidden `-` (and `[ ]`).
final class MarkerLayoutFragment: NSTextLayoutFragment {
    static func hasMarker(_ text: NSAttributedString) -> Bool {
        var found = false
        text.enumerateAttribute(.stacheMarker, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if value != nil { found = true; stop.pointee = true }
        }
        return found
    }

    override func draw(at point: CGPoint, in context: CGContext) {
        super.draw(at: point, in: context)
        guard let paragraph = textElement as? NSTextParagraph else { return }
        let text = paragraph.attributedString
        text.enumerateAttribute(.stacheMarker, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let raw = value as? String, let marker = ListMarker(rawValue: raw),
                  let line = textLineFragments.first(where: { NSLocationInRange(range.location, $0.characterRange) })
            else { return }
            let font = text.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
                ?? .systemFont(ofSize: NSFont.systemFontSize)
            let bounds = line.typographicBounds
            let x = point.x + bounds.minX + line.locationForCharacter(at: range.location).x
            let baseline = point.y + bounds.minY + line.glyphOrigin.y
            Self.draw(marker, x: x, baseline: baseline, font: font, in: context)
        }
    }

    /// The box drawn for `[ ]` / `[x]`, as on the help card. `MarkdownTheme` sizes the hidden text to it.
    static func checkboxImage(checked: Bool, font: NSFont) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: font.pointSize, weight: .regular)
            .applying(.init(paletteColors: [checked ? .secondaryLabelColor : .labelColor]))
        return NSImage(systemSymbolName: checked ? "checkmark.square" : "square", accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
    }

    /// Text views draw flipped: y grows downwards, so "above the baseline" is a smaller y.
    private static func draw(_ marker: ListMarker, x: CGFloat, baseline: CGFloat, font: NSFont, in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)

        switch marker {
        case .bullet:
            let size = (font.pointSize * 0.32).rounded()
            let centre = baseline - font.xHeight / 2
            NSColor.labelColor.setFill()
            NSBezierPath(ovalIn: CGRect(x: x + 1, y: centre - size / 2, width: size, height: size)).fill()
        case .box, .checkedBox:
            guard let image = checkboxImage(checked: marker == .checkedBox, font: font) else { return }
            let size = image.size
            let centre = baseline - font.capHeight / 2
            image.draw(in: CGRect(x: x, y: centre - size.height / 2, width: size.width, height: size.height),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }
}
