import AppKit

/// Drawer-wide note shortcuts (decision 036). They are handled by the drawer's key monitor,
/// so they work wherever focus is: the editor, the clipboard search field or the sidebar.
enum NotesKeyCommand: Equatable {
    case newNote
    case nextNote
    case previousNote
    case toggleSidebar
    case toggleMarkdownHelp

    private static let tabKey: UInt16 = 48
    private static let leftBracketKey: UInt16 = 33
    private static let rightBracketKey: UInt16 = 30
    private static let slashKey: UInt16 = 44

    /// - ⌘N: new note
    /// - ⌃Tab / ⌃⇧Tab and ⇧⌘] / ⇧⌘[: next / previous note
    /// - ⌥⌘S: show or hide the sidebar (as in Apple Notes)
    /// - ⌘/: show or hide the markdown help (decision 049)
    init?(keyCode: UInt16, charactersIgnoringModifiers: String?, modifierFlags: NSEvent.ModifierFlags) {
        let flags = modifierFlags.intersection([.command, .shift, .option, .control])
        let key = charactersIgnoringModifiers?.lowercased()
        switch flags {
        case [.command] where key == "n":
            self = .newNote
        case [.control] where keyCode == Self.tabKey:
            self = .nextNote
        case [.control, .shift] where keyCode == Self.tabKey:
            self = .previousNote
        case [.command, .shift] where keyCode == Self.rightBracketKey || key == "}" || key == "]":
            self = .nextNote
        case [.command, .shift] where keyCode == Self.leftBracketKey || key == "{" || key == "[":
            self = .previousNote
        case [.command, .option] where keyCode == 1 /* S */ || key == "s" || key == "ß":
            self = .toggleSidebar
        case [.command] where keyCode == Self.slashKey || key == "/":
            self = .toggleMarkdownHelp
        default:
            return nil
        }
    }

    init?(event: NSEvent) {
        guard event.type == .keyDown else { return nil }
        self.init(keyCode: event.keyCode, charactersIgnoringModifiers: event.charactersIgnoringModifiers,
                  modifierFlags: event.modifierFlags)
    }
}
