import Foundation
import Testing
@testable import Stache

@MainActor
struct ClipStoreTests {
    /// Store with a controllable clock and no file.
    private func makeStore(file: ClipFile? = nil) -> (ClipStore, () -> Void) {
        var time = Date(timeIntervalSince1970: 1_000_000)
        let store = ClipStore(file: file, saveDelay: .milliseconds(10), now: { time })
        return (store, { time += 60 })
    }

    @Test func newestFirst() {
        let (store, tick) = makeStore()
        store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        tick()
        store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        #expect(store.clips.map(\.plain) == ["b", "a"])
    }

    @Test func dedupeMovesExistingToTopAndRefreshesTimestamp() {
        let (store, tick) = makeStore()
        let first = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        tick()
        store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        tick()
        let again = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        #expect(store.clips.map(\.plain) == ["a", "b"])
        #expect(again.id == first.id)
        #expect(again.createdAt > first.createdAt)
    }

    @Test func dedupeKeepsPinnedState() {
        let (store, _) = makeStore()
        let clip = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(clip.id)
        store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        #expect(store.clips.count == 1)
        #expect(store.clips.first?.pinned == true)
    }

    @Test func oldestUnpinnedRollsOffAt51() {
        let (store, _) = makeStore()
        for i in 0..<ClipStore.maxUnpinned {
            store.add(plain: "clip \(i)", rtf: nil, sourceAppBundleID: nil)
        }
        #expect(store.clips.count == 50)
        store.add(plain: "clip 50", rtf: nil, sourceAppBundleID: nil)
        #expect(store.clips.count == 50)
        #expect(!store.clips.contains { $0.plain == "clip 0" })
        #expect(store.clips.first?.plain == "clip 50")
    }

    @Test func pinsDoNotCountTowardsTheCap() {
        let (store, _) = makeStore()
        let keep = store.add(plain: "keep me", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(keep.id)
        for i in 0..<60 {
            store.add(plain: "clip \(i)", rtf: nil, sourceAppBundleID: nil)
        }
        #expect(store.recent.count == 50)
        #expect(store.pinned.map(\.plain) == ["keep me"])
    }

    @Test func pinsAreCappedAt20() {
        let (store, _) = makeStore()
        var ids: [Clip.ID] = []
        for i in 0..<21 {
            ids.append(store.add(plain: "clip \(i)", rtf: nil, sourceAppBundleID: nil).id)
        }
        for id in ids.prefix(20) {
            let pinned = store.togglePin(id)
            #expect(pinned)
        }
        let twentyFirst = store.togglePin(ids[20])
        #expect(!twentyFirst)
        #expect(store.pinned.count == 20)
        // Unpinning still works at the cap.
        let unpinned = store.togglePin(ids[0])
        #expect(unpinned)
        #expect(store.pinned.count == 19)
    }

    @Test func orderedPutsPinnedFirst() {
        let (store, _) = makeStore()
        let a = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(a.id)
        #expect(store.ordered.map(\.plain) == ["a", "b"])
    }

    @Test func deleteRemovesClip() {
        let (store, _) = makeStore()
        let a = store.add(plain: "a", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "b", rtf: nil, sourceAppBundleID: nil)
        store.delete(a.id)
        #expect(store.clips.map(\.plain) == ["b"])
    }

    @Test func searchIsCaseInsensitiveContains() {
        let (store, _) = makeStore()
        store.add(plain: "Hello World", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "goodbye", rtf: nil, sourceAppBundleID: nil)
        #expect(store.search("WORLD").map(\.plain) == ["Hello World"])
        #expect(store.search("o").count == 2)
        #expect(store.search("").count == 2)
        #expect(store.search("xyz").isEmpty)
    }

    @Test func searchMatchesSourceAppName() {
        let names = ["com.apple.Safari": "Safari", "com.microsoft.VSCode": "Visual Studio Code"]
        let store = ClipStore(file: nil, appName: { names[$0] })
        store.add(plain: "https://example.com", rtf: nil, sourceAppBundleID: "com.apple.Safari")
        store.add(plain: "let x = 1", rtf: nil, sourceAppBundleID: "com.microsoft.VSCode")
        store.add(plain: "from nowhere", rtf: nil, sourceAppBundleID: "com.example.uninstalled")
        store.add(plain: "no source", rtf: nil, sourceAppBundleID: nil)

        #expect(store.search("safari").map(\.plain) == ["https://example.com"])
        #expect(store.search("studio").map(\.plain) == ["let x = 1"])
        // Bundle IDs themselves are not searched: "com" would match everything.
        #expect(store.search("com.example").isEmpty)
        // Text and app-name matches combine, in display order.
        #expect(store.search("x").map(\.plain) == ["let x = 1", "https://example.com"])
    }

    @Test func persistenceRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "StacheTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "clips.json")

        let (store, _) = makeStore(file: ClipFile(url: url))
        let rtf = Data("{\\rtf1 x}".utf8)
        store.add(plain: "one", rtf: rtf, sourceAppBundleID: "com.apple.TextEdit")
        let pinned = store.add(plain: "two", rtf: nil, sourceAppBundleID: nil)
        store.togglePin(pinned.id)
        await store.saveNow()

        let fileExists = FileManager.default.fileExists(atPath: url.path)
        #expect(fileExists)

        let reloaded = ClipStore(file: ClipFile(url: url))
        await reloaded.load()
        #expect(reloaded.clips == store.clips)
    }

    @Test func debouncedSaveWritesAfterDelay() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "StacheTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "clips.json")

        let (store, _) = makeStore(file: ClipFile(url: url))
        store.add(plain: "later", rtf: nil, sourceAppBundleID: nil)
        let existsImmediately = FileManager.default.fileExists(atPath: url.path)
        #expect(!existsImmediately)

        try await Task.sleep(for: .milliseconds(300))
        let reloaded = ClipStore(file: ClipFile(url: url))
        await reloaded.load()
        #expect(reloaded.clips.map(\.plain) == ["later"])
    }

    @Test func corruptFileIsMovedAsideNotLost() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "StacheTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "clips.json")
        try Data("not json".utf8).write(to: url)

        let store = ClipStore(file: ClipFile(url: url))
        await store.load()
        #expect(store.clips.isEmpty)
        let backupExists = FileManager.default.fileExists(atPath: directory.appending(path: "clips.corrupt.json").path)
        #expect(backupExists)
    }

    @Test func loadKeepsClipsCapturedBeforeLoadFinished() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "StacheTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "clips.json")
        try ClipFile.write([Clip(plain: "saved"), Clip(plain: "dup")], to: url)

        let store = ClipStore(file: ClipFile(url: url))
        store.add(plain: "fresh", rtf: nil, sourceAppBundleID: nil)
        store.add(plain: "dup", rtf: nil, sourceAppBundleID: nil)
        await store.load()
        #expect(store.clips.map(\.plain) == ["dup", "fresh", "saved"])
    }

    @Test func relativeAgeFormatting() {
        let now = Date(timeIntervalSince1970: 100_000)
        #expect(ClipRow.relativeAge(from: now.addingTimeInterval(-10), to: now) == "now")
        #expect(ClipRow.relativeAge(from: now.addingTimeInterval(-120), to: now) == "2 min")
        #expect(ClipRow.relativeAge(from: now.addingTimeInterval(-7_200), to: now) == "2 h")
        #expect(ClipRow.relativeAge(from: now.addingTimeInterval(-172_800), to: now) == "2 d")
    }
}
