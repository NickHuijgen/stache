import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import Stache

/// The global shortcut that opens the drawer (decision 050).
struct ShortcutTests {
    private let letters: (UInt16) -> String? = { code in code == UInt16(kVK_ANSI_V) ? "v" : nil }

    @Test func theDefaultIsControlOptionSpace() {
        #expect(Shortcut.defaultOpen.displayName(character: letters) == "⌃⌥Space")
        #expect(Shortcut.check(.defaultOpen) == nil)
    }

    @Test func namesFollowApplesModifierOrder() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command, .shift, .option, .control])
        #expect(shortcut.displayName(character: letters) == "⌃⌥⇧⌘V")
        #expect(Shortcut(keyCode: UInt16(kVK_F5), modifiers: []).displayName(character: letters) == "F5")
        #expect(Shortcut(keyCode: 200, modifiers: .command).displayName(character: letters) == "⌘Key 200")
    }

    @Test func storageRoundTrips() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command, .option])
        #expect(Shortcut(stored: shortcut.stored) == shortcut)
        #expect(Shortcut(stored: "") == nil)
        #expect(Shortcut(stored: "garbage") == nil)
        #expect(Shortcut(stored: "\(kVK_ANSI_V):0") == nil) // not allowed: no modifier
    }

    @Test func onlyTheFourModifiersAreKept() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .option, .capsLock, .function])
        #expect(shortcut.modifiers == [.control, .option])
    }

    @Test func aKeyNeedsControlOptionOrCommand() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [])) == .needsModifier)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: .shift)) == .needsModifier)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: .option)) == nil)
    }

    @Test func functionKeysNeedAModifierToo() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_F13), modifiers: [])) == .needsModifier)
    }

    @Test func commonKeysAreReserved() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Escape), modifiers: [])) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Return), modifiers: .shift)) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Return), modifiers: .command)) == nil)
    }

    @Test func carbonModifiers() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .option])
        #expect(shortcut.carbonModifiers == UInt32(controlKey | optionKey))
    }

    @Test func settingFallsBackToTheDefaultAndCanBeTurnedOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "ShortcutTests-\(UUID())"))
        #expect(AppSettings.openShortcut(defaults) == .defaultOpen)
        AppSettings.setOpenShortcut(nil, defaults)
        #expect(AppSettings.openShortcut(defaults) == nil)
        let custom = Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command, .option])
        AppSettings.setOpenShortcut(custom, defaults)
        #expect(AppSettings.openShortcut(defaults) == custom)
    }
}
