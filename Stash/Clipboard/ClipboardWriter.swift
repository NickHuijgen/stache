import AppKit

/// Writes a clip back to the general pasteboard (SPEC §5.4).
@MainActor
enum ClipboardWriter {
    /// - Parameter plainOnly: ⌥-click / ⌥-Return: write only `.string` (no RTF).
    static func copy(_ clip: Clip, plainOnly: Bool, to pasteboard: NSPasteboard = .general) {
        var types: [NSPasteboard.PasteboardType] = [.string, .stashInternal]
        let rtf = plainOnly ? nil : clip.rtf
        if rtf != nil { types.insert(.rtf, at: 0) }

        pasteboard.declareTypes(types, owner: nil)
        if let rtf { pasteboard.setData(rtf, forType: .rtf) }
        pasteboard.setString(clip.plain, forType: .string)
        pasteboard.setData(Data(), forType: .stashInternal)
    }

    /// Writes edited text: plain only (editing drops formatting, decision 032).
    static func copyPlain(_ text: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.declareTypes([.string, .stashInternal], owner: nil)
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: .stashInternal)
    }
}
