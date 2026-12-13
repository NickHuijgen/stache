import AppKit

/// The parts of `NSPasteboard` the monitor needs, so filtering and dedupe can be
/// tested with a fake pasteboard.
@MainActor
protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    var accessBehavior: NSPasteboard.AccessBehavior { get }
    /// Type identifiers of the current contents (no data is read).
    var typeIdentifiers: [String] { get }
    func readString() -> String?
    func readRTF() -> Data?
    /// Raw data for a type identifier (used for images).
    func readData(forType type: String) -> Data?
}

extension NSPasteboard: PasteboardReading {
    var typeIdentifiers: [String] { types?.map(\.rawValue) ?? [] }

    func readString() -> String? {
        if let string = string(forType: .string) { return string }
        // RTF-only content: fall back to its plain text.
        guard let rtf = readRTF() else { return nil }
        return NSAttributedString(rtf: rtf, documentAttributes: nil)?.string
    }

    func readRTF() -> Data? {
        data(forType: .rtf)
    }

    func readData(forType type: String) -> Data? {
        data(forType: NSPasteboard.PasteboardType(type))
    }
}

extension NSPasteboard.PasteboardType {
    /// Private marker Stache adds to its own writes, so the monitor skips them.
    static let stacheInternal = NSPasteboard.PasteboardType(ClipboardFilter.internalType)
}
