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
        #expect(Shortcut(keyCode: UInt16(kVK_F5), modifiers: .control).displayName(character: letters) == "⌃F5")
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

    @Test func aKeyNeedsControlOrOptionWithCommand() {
        let needs = Shortcut.Problem.needsControlOrOptionCommand
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: [])) == needs)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_V), modifiers: .shift)) == needs)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_K), modifiers: [.option, .command])) == nil)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_E), modifiers: .control)) == nil)
    }

    @Test func optionAloneTypesCharacters() {
        let needs = Shortcut.Problem.needsControlOrOptionCommand
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_E), modifiers: .option)) == needs) // é
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_ANSI_U), modifiers: [.option, .shift])) == needs)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Space), modifiers: .option)) == needs)
    }

    @Test func commandShortcutsBelongToApps() {
        for key in [kVK_ANSI_V, kVK_ANSI_C, kVK_ANSI_W, kVK_ANSI_Q, kVK_ANSI_Z, kVK_Space, kVK_Tab] {
            #expect(Shortcut.check(Shortcut(keyCode: UInt16(key), modifiers: .command)) == .needsControlOrOptionCommand)
            #expect(Shortcut.check(Shortcut(keyCode: UInt16(key), modifiers: [.command, .shift])) == .needsControlOrOptionCommand)
        }
    }

    @Test func functionKeysAreRefused() {
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_F13), modifiers: [])) == .functionKey)
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_F5), modifiers: [.control, .option])) == .functionKey)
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
        #expect(Shortcut.check(Shortcut(keyCode: UInt16(kVK_Return), modifiers: .control)) == nil)
    }

    @Test func carbonModifiers() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.control, .option])
        #expect(shortcut.carbonModifiers == UInt32(controlKey | optionKey))
    }

    @Test func storedValues() {
        #expect(AppSettings.openShortcut(stored: nil) == .defaultOpen)
        #expect(AppSettings.openShortcut(stored: "") == nil)
        #expect(AppSettings.openShortcut(stored: "9:1048576") == nil) // ⌘V: no longer allowed, so off
        let custom = Shortcut(keyCode: UInt16(kVK_ANSI_K), modifiers: [.option, .command])
        #expect(AppSettings.openShortcut(stored: custom.stored) == custom)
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
