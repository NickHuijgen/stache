import AppKit

extension NSTextView {
    /// Handles ⌘Z / ⇧⌘Z / ⌘X / ⌘C / ⌘V / ⌘A directly. Stache's drawer is a non-activating panel in
    /// an agent app, so the main menu's key equivalents never reach its text views.
    /// Returns `false` for anything else, so the caller can fall back to `super`.
    func performStandardEditingShortcut(_ event: NSEvent) -> Bool {
        guard window?.firstResponder === self, event.type == .keyDown else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command), !flags.contains(.control), !flags.contains(.option) else { return false }
        let shift = flags.contains(.shift)
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": shift ? undoManager?.redo() : undoManager?.undo()
        case "x" where !shift: cut(nil)
        case "c" where !shift: copy(nil)
        case "v" where !shift: pasteAsPlainText(nil)
        case "a" where !shift: selectAll(nil)
        default: return false
        }
        return true
    }
}
