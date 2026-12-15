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

    @Test func aKeyNeedsControlOrOption() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [])) == .needsControlOrOption)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: .shift)) == .needsControlOrOption)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: .option)) == nil)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_K), modifiers: [.option, .command])) == nil)
    }

    @Test func commandShortcutsBelongToApps() {
        for key in [kVK_ANSI_V, kVK_ANSI_C, kVK_ANSI_W, kVK_ANSI_Q, kVK_ANSI_Z, kVK_Space, kVK_Tab] {
            #expect(Shortcut.check(Shortcut(keyCode: UInt16(key), modifiers: .command)) == .needsControlOrOption)
            #expect(Shortcut.check(Shortcut(keyCode: UInt16(key), modifiers: [.command, .shift])) == .needsControlOrOption)
        }
    }

    @Test func functionKeysNeedAModifierToo() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_F13), modifiers: [])) == .needsControlOrOption)
    }

    @Test func systemControlCombinationsAreReserved() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Space), modifiers: .control)) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .shift])) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Tab), modifiers: .control)) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .option])) == nil)
    }

    @Test func commonKeysAreReserved() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Escape), modifiers: [])) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Return), modifiers: .shift)) == .reservedKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Return), modifiers: .option)) == nil)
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
