import Foundation
import Testing
@testable import Stache

/// Current clip tracking and live editing (decision 032).
@MainActor
struct ClipEditingTests {
    private func makeMonitor(
        _ pasteboard: FakePasteboard,
        store: ClipStore,
        defaults: UserDefaults = .isolatedForTests(),
        frontmost: String? = "com.apple.TextEdit"
    ) -> ClipboardMonitor {
        ClipboardMonitor(
            store: store,
            pasteboard: pasteboard,
            frontmostBundleID: { frontmost },
            excludedBundleIDs: { ["com.1password.1password"] },
            isPaused: { false },
            defaults: defaults
        )
    }

    // MARK: Current clip

    @Test func capturedCopyBecomesCurrent() {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil)
        let monitor = makeMonitor(pasteboard, store: store)

        pasteboard.copy("first")
        _ = monitor.checkForChanges()
        pasteboard.copy("second")
        _ = monitor.checkForChanges()

        let current = store.current?.plain
        #expect(current == "second")
    }

    @Test func copyingSomethingStacheSkipsClearsCurrent() {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil)
        let monitor = makeMonitor(pasteboard, store: store)

        pasteboard.copy("visible")
        _ = monitor.checkForChanges()
        pasteboard.copy("hunter2", extraTypes: [ClipboardFilter.concealedType])
        _ = monitor.checkForChanges()

        #expect(store.currentID == nil)
        #expect(store.clips.map(\.plain) == ["visible"])
    }

    @Test func writingAClipMakesItCurrentWithoutReadingItBack() {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil)
        let monitor = makeMonitor(pasteboard, store: store)
        let old = store.add(plain: "old", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "new", rtf: nil, sourceAppBundleID: nil)

        pasteboard.copy("old", extraTypes: [ClipboardFilter.internalType])
        monitor.didWrite(clipID: old.id)
        let decision = monitor.checkForChanges()

        #expect(decision == nil)
        #expect(store.currentID == old.id)
    }

    @Test func currentSurvivesRelaunchOnlyIfClipboardUnchanged() {
        let pasteboard = FakePasteboard()
        let defaults = UserDefaults.isolatedForTests()
        let firstStore = ClipStore(file: nil)
        let first = makeMonitor(pasteboard, store: firstStore, defaults: defaults)
        pasteboard.copy("kept")
        _ = first.checkForChanges()
        let id = firstStore.currentID

        // Relaunch with the same pasteboard: restored.
        let secondStore = ClipStore(file: nil)
        _ = makeMonitor(pasteboard, store: secondStore, defaults: defaults)
        #expect(secondStore.currentID == id)

        // Relaunch after something else was copied: not restored.
        pasteboard.copy("changed while Stache was not running")
        let thirdStore = ClipStore(file: nil)
        _ = makeMonitor(pasteboard, store: thirdStore, defaults: defaults)
        #expect(thirdStore.currentID == nil)
    }

    @Test func deletingTheCurrentClipClearsCurrent() {
        let store = ClipStore(file: nil)
        let clip = store.add(plain: "x", rtf: nil, sourceAppBundleID: nil)
        store.setCurrent(clip.id)
        store.delete(clip.id)
        #expect(store.currentID == nil)
    }

    @Test func trimmingNeverRemovesTheCurrentClip() {
        let store = ClipStore(file: nil)
        let oldest = store.add(plain: "oldest", rtf: nil, sourceAppBundleID: nil)
        store.setCurrent(oldest.id)
        for i in 0..<ClipStore.maxUnpinned {
            store.add(plain: "clip \(i)", rtf: nil, sourceAppBundleID: nil)
        }
        #expect(store.clips.contains { $0.id == oldest.id })
        #expect(store.recent.count == ClipStore.maxUnpinned)
    }

    // MARK: Editing

    @Test func updateTextDropsFormattingAndMergesDuplicates() {
        let store = ClipStore(file: nil)
        let duplicate = store.add(plain: "hello world", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(duplicate.id)
        let edited = store.add(plain: "hello", rtf: Data([1, 2, 3]), sourceAppBundleID: nil)

        let changed = store.updateText(edited.id, to: "hello world")
        #expect(changed)
        let result = store.clips.first { $0.id == edited.id }
        #expect(result?.plain == "hello world")
        #expect(result?.rtf == nil)
        #expect(result?.pinned == true) // pin carried over from the merged duplicate
        #expect(store.clips.count == 1)
    }

    @Test func editsAreDebouncedThenWritten() async throws {
        let store = ClipStore(file: nil)
        let clip = store.add(plain: "draft", rtf: nil, sourceAppBundleID: nil)
        var writes: [String] = []
        let session = ClipEditSession(store: store, debounce: .milliseconds(20)) { text, _ in writes.append(text) }

        session.begin(clip.id)
        session.textChanged("draft 1")
        session.textChanged("draft 12")
        #expect(writes.isEmpty)

        try await Task.sleep(for: .milliseconds(120))
        #expect(writes == ["draft 12"])
        #expect(store.clips.first?.plain == "draft 12")
    }

    @Test func endingAppliesPendingTextImmediately() {
        let store = ClipStore(file: nil)
        let clip = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        var writes: [String] = []
        let session = ClipEditSession(store: store, debounce: .seconds(10)) { text, _ in writes.append(text) }

        session.begin(clip.id)
        session.textChanged("ab")
        session.end()

        #expect(writes == ["ab"])
        #expect(session.editingID == nil)
    }

    @Test func emptyTextIsNeverWritten() {
        let store = ClipStore(file: nil)
        let clip = store.add(plain: "keep me", rtf: nil, sourceAppBundleID: nil)
        var writes: [String] = []
        let session = ClipEditSession(store: store) { text, _ in writes.append(text) }

        session.begin(clip.id)
        session.textChanged("  \n ")
        session.end()

        #expect(writes.isEmpty)
        #expect(store.clips.first?.plain == "keep me")
    }

    @Test func switchingClipsFlushesThePreviousEdit() {
        let store = ClipStore(file: nil)
        let a = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        let b = store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        var writes: [(String, Clip.ID)] = []
        let session = ClipEditSession(store: store, debounce: .seconds(10)) { writes.append(($0, $1)) }

        session.begin(a.id)
        session.textChanged("a edited")
        session.begin(b.id)

        #expect(writes.count == 1)
        #expect(writes.first?.0 == "a edited")
        #expect(writes.first?.1 == a.id)
        #expect(session.editingID == b.id)
    }
}
