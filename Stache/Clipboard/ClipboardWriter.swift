import AppKit

/// Writes a clip back to the general pasteboard (decisions 009, 021).
@MainActor
enum ClipboardWriter {
    /// - Parameter plainOnly: ⌥-click / ⌥-Return: write only `.string` (no RTF). Ignored for images.
    /// - Parameter images: where image clips' files live (needed to copy an image clip).
    static func copy(
        _ clip: Clip,
        plainOnly: Bool,
        images: ImageFileStore? = nil,
        to pasteboard: NSPasteboard = StacheInstance.pasteboard
    ) {
        if let fileName = clip.imageFile {
            copyImage(fileName, images: images, to: pasteboard)
            return
        }
        var types: [NSPasteboard.PasteboardType] = [.string, .stacheInternal]
        let rtf = plainOnly ? nil : clip.rtf
        if rtf != nil { types.insert(.rtf, at: 0) }

        pasteboard.declareTypes(types, owner: nil)
        if let rtf { pasteboard.setData(rtf, forType: .rtf) }
        pasteboard.setString(clip.plain, forType: .string)
        pasteboard.setData(Data(), forType: .stacheInternal)
    }

    /// Image clips go back as PNG only (decision 033): every current macOS app reads PNG, and an
    /// eager TIFF copy of a large screenshot would cost tens of MB.
    private static func copyImage(_ fileName: String, images: ImageFileStore?, to pasteboard: NSPasteboard) {
        guard let png = images?.readPNG(fileName) else { return }
        pasteboard.declareTypes([.png, .stacheInternal], owner: nil)
        pasteboard.setData(png, forType: .png)
        pasteboard.setData(Data(), forType: .stacheInternal)
    }

    /// Writes edited text: plain only (editing drops formatting, decision 032).
    static func copyPlain(_ text: String, to pasteboard: NSPasteboard = StacheInstance.pasteboard) {
        pasteboard.declareTypes([.string, .stacheInternal], owner: nil)
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: .stacheInternal)
    }
}
