import Foundation
import Testing
@testable import Stache

@MainActor
struct SettingsTests {
    /// Fresh, isolated defaults per test.
    private func makeDefaults() -> UserDefaults {
        let name = "StacheTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsMatchTheSpec() {
        let d = makeDefaults()
        #expect(AppSettings.drawerHeight(d) == 0.4)
        #expect(AppSettings.drawerOpacity(d) == 0.35)
        #expect(AppSettings.gestureThreshold(d) == 30)
        #expect(AppSettings.scratchpadFontSize(d) == 14)
        #expect(AppSettings.screenMode(d) == .pointer)
        #expect(!AppSettings.capturePaused(d))
        #expect(!AppSettings.clearHistoryOnQuit(d))
    }

    @Test func storedValuesAreClampedToTheirRanges() {
        let d = makeDefaults()
        d.set(5.0, forKey: AppSettings.Key.drawerHeight)
        d.set(2.0, forKey: AppSettings.Key.drawerOpacity)
        d.set(1.0, forKey: AppSettings.Key.gestureThreshold)
        d.set(100.0, forKey: AppSettings.Key.scratchpadFontSize)
        #expect(AppSettings.drawerHeight(d) == AppSettings.drawerHeightRange.upperBound)
        #expect(AppSettings.drawerOpacity(d) == AppSettings.drawerOpacityRange.upperBound)
        #expect(AppSettings.gestureThreshold(d) == AppSettings.gestureThresholdRange.lowerBound)
        #expect(AppSettings.scratchpadFontSize(d) == AppSettings.fontSizeRange.upperBound)
    }

    @Test func unknownScreenModeFallsBackToPointer() {
        let d = makeDefaults()
        d.set("somewhere", forKey: AppSettings.Key.screenMode)
        #expect(AppSettings.screenMode(d) == .pointer)
        d.set("main", forKey: AppSettings.Key.screenMode)
        #expect(AppSettings.screenMode(d) == .main)
    }

    @Test func sensitivityIsTheMirrorOfThreshold() {
        let range = AppSettings.gestureThresholdRange
        #expect(AppSettings.sensitivity(forThreshold: range.lowerBound) == range.upperBound)
        #expect(AppSettings.sensitivity(forThreshold: range.upperBound) == range.lowerBound)
        #expect(AppSettings.threshold(forSensitivity: AppSettings.sensitivity(forThreshold: 30)) == 30)
    }

    @Test func pausingSkipsWithoutReadingAndDoesNotImportOnResume() {
        let pasteboard = FakePasteboard()
        var paused = true
        let store = ClipStore(file: nil)
        let monitor = ClipboardMonitor(
            store: store,
            pasteboard: pasteboard,
            frontmostBundleID: { "com.apple.TextEdit" },
            excludedBundleIDs: { [] },
            isPaused: { paused },
            defaults: .isolatedForTests()
        )

        pasteboard.copy("secret while paused")
        let whilePaused = monitor.checkForChanges()
        #expect(whilePaused == .skip(.paused))
        #expect(pasteboard.contentReads == 0)
        #expect(store.clips.isEmpty)

        paused = false
        let afterResume = monitor.checkForChanges()
        #expect(afterResume == nil) // the paused copy is not picked up later
        #expect(store.clips.isEmpty)

        pasteboard.copy("after resume")
        _ = monitor.checkForChanges()
        #expect(store.clips.map(\.plain) == ["after resume"])
    }

    @Test func clearHistoryKeepsPins() {
        let store = ClipStore(file: nil)
        let keep = store.add(plain: "pinned", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(keep.id)

        store.clearHistory()
        #expect(store.clips.map(\.plain) == ["pinned"])
    }
}
