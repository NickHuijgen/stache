import AppKit
import Carbon.HIToolbox

/// A key combination for the global shortcut that opens the drawer (decision 050). Pure, so it can
/// be tested: storing, checking and naming a shortcut. Registering it is `OpenShortcut`'s job.
struct Shortcut: Equatable, Sendable {
    var keyCode: UInt16
    /// Only ⌃ ⌥ ⇧ ⌘ are kept.
    var modifiers: NSEvent.ModifierFlags

    static let relevantModifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    init(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(Self.relevantModifiers)
    }

    /// ⌃⌥Space: free in macOS and common apps (Spotlight is ⌘Space, input sources ⌃Space,
    /// Raycast and ChatGPT ⌥Space).
    static let defaultOpen = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .option])

    // MARK: - Storage

    /// `"<keyCode>:<modifier flags>"`. The settings value is a string; an empty one means "off".
    var stored: String { "\(keyCode):\(modifiers.rawValue)" }

    init?(stored: String) {
        let parts = stored.split(separator: ":")
        guard parts.count == 2, let code = UInt16(parts[0]), let flags = UInt(parts[1]) else { return nil }
        self.init(keyCode: code, modifiers: NSEvent.ModifierFlags(rawValue: flags))
        guard Self.check(self) == nil else { return nil }
    }

    // MARK: - Which combinations are allowed

    enum Problem: Equatable, Sendable {
        /// Needs ⌃, or ⌥ with ⌘. A global shortcut is handled before any app sees the key, so:
        /// - a key alone or with ⇧ would take that key from every app;
        /// - ⌘ combinations (⌘V, ⌘W, …) are apps' own menu shortcuts;
        /// - ⌥ alone or with ⇧ types characters and accents (⌥E é, ⌥U ü) on every Mac layout.
        case needsControlOrOptionCommand
        /// Esc, Return, Tab and Delete, and the system's ⌃Space and ⌃Tab.
        case reservedKey
        /// No F-key hot key fired in a test on macOS 27 (lesson 026).
        case functionKey

        var message: String {
            switch self {
            case .needsControlOrOptionCommand: "Use ⌃, or ⌥ together with ⌘."
            case .reservedKey: "That combination is taken by macOS."
            case .functionKey: "F-keys don't work as a global shortcut."
            }
        }
    }

    static func check(_ shortcut: Shortcut) -> Problem? {
        let code = Int(shortcut.keyCode)
        let mods = shortcut.modifiers
        if functionKeys.contains(code) { return .functionKey }
        if [kVK_Escape, kVK_Return, kVK_Tab, kVK_Delete, kVK_ForwardDelete].contains(code),
           mods.isDisjoint(with: [.control, .option, .command]) {
            return .reservedKey
        }
        let allowed = mods.contains(.control) || mods.isSuperset(of: [.option, .command])
        if !allowed { return .needsControlOrOptionCommand }
        // ⌃Space / ⌃⇧Space switch input sources; ⌃Tab / ⌃⇧Tab move between tabs in most apps.
        if [kVK_Space, kVK_Tab].contains(code), mods.subtracting(.shift) == .control { return .reservedKey }
        return nil
    }

    // MARK: - Carbon

    var carbonModifiers: UInt32 {
        var flags: Int = 0
        if modifiers.contains(.command) { flags |= cmdKey }
        if modifiers.contains(.option) { flags |= optionKey }
        if modifiers.contains(.control) { flags |= controlKey }
        if modifiers.contains(.shift) { flags |= shiftKey }
        return UInt32(flags)
    }

    // MARK: - Name

    /// How it's shown, in Apple's order: ⌃⌥⇧⌘ then the key, e.g. "⌃⌥Space".
    /// `character` gives the key's character on the current keyboard layout (letters, digits, …).
    func displayName(character: (UInt16) -> String? = KeyboardLayout.character) -> String {
        var name = ""
        if modifiers.contains(.control) { name += "⌃" }
        if modifiers.contains(.option) { name += "⌥" }
        if modifiers.contains(.shift) { name += "⇧" }
        if modifiers.contains(.command) { name += "⌘" }
        return name + Self.keyName(keyCode, character: character)
    }

    static func keyName(_ keyCode: UInt16, character: (UInt16) -> String?) -> String {
        if let name = specialKeyNames[Int(keyCode)] { return name }
        if let index = functionKeys.firstIndex(of: Int(keyCode)) { return "F\(index + 1)" }
        if let char = character(keyCode), !char.isEmpty { return char.uppercased() }
        return "Key \(keyCode)"
    }

    private static let specialKeyNames: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    static let functionKeys: [Int] = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]
}

/// The character a key types on the current keyboard layout, without modifiers.
enum KeyboardLayout {
    @Sendable static func character(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw -> String? in
            guard let layout = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var deadKeys: UInt32 = 0
            var chars = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count,
                                        &length, &chars)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: chars, count: length)
        }
    }
}
