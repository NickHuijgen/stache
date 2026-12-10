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
}
