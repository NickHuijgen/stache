import AppKit
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Stache

/// Images in the clipboard history (decision 033).
@MainActor
struct ClipImageTests {
    // MARK: Helpers

    private func tempDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "StacheImageTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A small solid-colour image encoded as PNG or TIFF.
    private func imageData(_ type: UTType, width: Int = 4, height: Int = 3, red: CGFloat = 1) -> Data {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: red, green: 0.2, blue: 0.4, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = context.makeImage()!
        let output = NSMutableData()
        let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }

    private func files(in directory: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []).sorted()
    }

    private func makeMonitor(
        _ pasteboard: FakePasteboard,
        store: ClipStore,
        frontmost: String? = "com.apple.Preview"
    ) -> ClipboardMonitor {
        ClipboardMonitor(
            store: store,
            pasteboard: pasteboard,
            frontmostBundleID: { frontmost },
            excludedBundleIDs: { ["com.1password.1password"] },
            isPaused: { false },
            defaults: .isolatedForTests()
        )
    }

    // MARK: Filter

    @Test func imageWithoutTextIsCaptured() {
        let png = imageData(.png)
        let decision = ClipboardFilter.evaluate(
            types: [ClipboardFilter.pngType], frontmostBundleID: nil, excludedBundleIDs: [],
            readPlain: { nil }, readRTF: { nil }, readData: { _ in png }
        )
        #expect(decision == .captureImage(png))
    }

    @Test func textWinsOverImage() {
        let decision = ClipboardFilter.evaluate(
            types: [ClipboardFilter.plainTextType, ClipboardFilter.pngType], frontmostBundleID: nil,
            excludedBundleIDs: [], readPlain: { "caption" }, readRTF: { nil }, readData: { _ in Data([1]) }
        )
        #expect(decision == .capture(plain: "caption", rtf: nil))
    }

    @Test func finderFileCopiesAreSkippedWithoutReading() {
        var reads = 0
        let decision = ClipboardFilter.evaluate(
            types: [ClipboardFilter.fileURLType, ClipboardFilter.tiffType], frontmostBundleID: nil,
            excludedBundleIDs: [], readPlain: { nil }, readRTF: { nil },
            readData: { _ in reads += 1; return Data([1]) }
        )
        #expect(decision == .skip(.unsupported))
        #expect(reads == 0)
    }

    @Test func oversizedImagesAreSkipped() {
        let decision = ClipboardFilter.evaluate(
            types: [ClipboardFilter.pngType], frontmostBundleID: nil, excludedBundleIDs: [],
            readPlain: { nil }, readRTF: { nil }, readData: { _ in Data(count: 11) }, maxImageBytes: 10
        )
        #expect(decision == .skip(.imageTooLarge))
    }

    @Test(arguments: [
        ([ClipboardFilter.pngType, ClipboardFilter.concealedType], "com.apple.Preview"),
        ([ClipboardFilter.pngType], "com.1password.1password"),
        ([ClipboardFilter.pngType, ClipboardFilter.internalType], "com.apple.Preview"),
    ])
    func privacyRulesSkipImagesWithoutReadingData(types: [String], frontmost: String) {
        var reads = 0
        let decision = ClipboardFilter.evaluate(
            types: types, frontmostBundleID: frontmost, excludedBundleIDs: ["com.1password.1password"],
            readPlain: { nil }, readRTF: { nil }, readData: { _ in reads += 1; return Data([1]) }
        )
        let skipped = if case .skip = decision { true } else { false }
        #expect(skipped)
        #expect(reads == 0)
    }

    // MARK: Store

    @Test func pngIsStoredAsIsAndTiffConvertedToPng() async throws {
        let directory = tempDirectory()
        let images = ImageFileStore(directory: directory)
        let png = imageData(.png, width: 4, height: 3)

        let storedPNG = try #require(try await images.store(png))
        let written = try Data(contentsOf: images.url(for: storedPNG.fileName))
        #expect(written == png)
        #expect(storedPNG.width == 4)
        #expect(storedPNG.height == 3)

        let tiff = imageData(.tiff, width: 5, height: 2)
        let storedTIFF = try #require(try await images.store(tiff))
        let convertedData = try Data(contentsOf: images.url(for: storedTIFF.fileName))
        let source = try #require(CGImageSourceCreateWithData(convertedData as CFData, nil))
        let type = CGImageSourceGetType(source) as String?
        #expect(type == UTType.png.identifier)
        #expect(storedTIFF.width == 5)
    }

    @Test func sameImageTwiceIsDeduplicated() async {
        let directory = tempDirectory()
        let store = ClipStore(file: nil, images: ImageFileStore(directory: directory))
        let png = imageData(.png)

        let first = await store.addImage(png, sourceAppBundleID: nil)
        store.add(plain: "text in between", rtf: nil, sourceAppBundleID: nil)
        let second = await store.addImage(png, sourceAppBundleID: nil)

        #expect(first?.id == second?.id)
        #expect(store.clips.first?.id == first?.id)
        #expect(store.clips.count == 2)
        #expect(files(in: directory).count == 1)
    }

    @Test func imagesAreNotMatchedBySearchButShowWithoutQuery() async {
        let store = ClipStore(file: nil, images: ImageFileStore(directory: tempDirectory()))
        await store.addImage(imageData(.png), sourceAppBundleID: nil)
        store.add(plain: "hello", rtf: nil, sourceAppBundleID: nil)

        let all = store.search("")
        let matches = store.search("h")
        #expect(all.count == 2)
        #expect(matches.map(\.plain) == ["hello"])
    }

    @Test func imagesMatchSearchBySourceAppName() async {
        let store = ClipStore(
            file: nil, images: ImageFileStore(directory: tempDirectory()),
            appName: { $0 == "com.apple.Preview" ? "Preview" : nil }
        )
        let image = await store.addImage(imageData(.png), sourceAppBundleID: "com.apple.Preview")
        store.add(plain: "hello", rtf: nil, sourceAppBundleID: nil)

        #expect(store.search("preview").map(\.id) == [image?.id])
    }

    @Test func deleteClearAndTrimRemoveImageFiles() async {
        let directory = tempDirectory()
        let store = ClipStore(file: nil, images: ImageFileStore(directory: directory))

        let deleted = await store.addImage(imageData(.png, red: 0.1), sourceAppBundleID: nil)
        let pinned = await store.addImage(imageData(.png, red: 0.2), sourceAppBundleID: nil)
        _ = await store.addImage(imageData(.png, red: 0.3), sourceAppBundleID: nil)
        store.togglePin(pinned!.id)
        #expect(files(in: directory).count == 3)

        store.delete(deleted!.id)
        await store.settleFileWork()
        #expect(files(in: directory).count == 2)

        store.clearHistory()
        await store.settleFileWork()
        let remaining = files(in: directory)
        #expect(remaining == [pinned!.imageFile!])

        // Trimming: an unpinned image that rolls off the end loses its file.
        store.togglePin(pinned!.id)
        for i in 0..<ClipStore.maxUnpinned {
            store.add(plain: "clip \(i)", rtf: nil, sourceAppBundleID: nil)
        }
        await store.settleFileWork()
        #expect(files(in: directory).isEmpty)
        let imageCount = store.clips.filter(\.isImage).count
        #expect(imageCount == 0)
    }

    @Test func loadRemovesOrphanFilesAndClipsWithMissingFiles() async throws {
        let directory = tempDirectory()
        let historyURL = directory.deletingLastPathComponent()
            .appending(path: "clips-\(UUID().uuidString).json")
        let images = ImageFileStore(directory: directory)
        let store = ClipStore(file: ClipFile(url: historyURL), images: images, saveDelay: .milliseconds(1))
        let kept = try #require(await store.addImage(imageData(.png, red: 0.5), sourceAppBundleID: nil))
        let lost = try #require(await store.addImage(imageData(.png, red: 0.6), sourceAppBundleID: nil))
        await store.saveNow()

        // A file deleted by hand, and a file no clip refers to.
        try FileManager.default.removeItem(at: images.url(for: lost.imageFile!))
        try Data([1, 2, 3]).write(to: images.url(for: "orphan.png"))

        let reloaded = ClipStore(file: ClipFile(url: historyURL), images: images)
        await reloaded.load(orphanMinimumAge: 0)

        #expect(reloaded.clips.map(\.id) == [kept.id])
        #expect(files(in: directory) == [kept.imageFile!])
    }

    @Test func historyWrittenBeforeImagesStillDecodes() async throws {
        let url = tempDirectory().appending(path: "clips.json")
        let oldJSON = """
        [{"createdAt":"2026-12-01T10:00:00Z","id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",
          "pinned":true,"plain":"from v1","sourceAppBundleID":"com.apple.TextEdit"}]
        """
        try Data(oldJSON.utf8).write(to: url)

        let store = ClipStore(file: ClipFile(url: url))
        await store.load()

        let clip = try #require(store.clips.first)
        #expect(clip.plain == "from v1")
        #expect(clip.pinned)
        #expect(!clip.isImage)
    }

    // MARK: Monitor

    @Test func copiedImageBecomesCurrentAfterStoring() async {
        let directory = tempDirectory()
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil, images: ImageFileStore(directory: directory))
        let monitor = makeMonitor(pasteboard, store: store)

        pasteboard.copyImage(imageData(.tiff), type: ClipboardFilter.tiffType)
        let decision = monitor.checkForChanges()
        await monitor.settleImageCapture()

        let captured = if case .captureImage = decision { true } else { false }
        #expect(captured)
        let current = store.current
        #expect(current?.isImage == true)
        #expect(current?.sourceAppBundleID == "com.apple.Preview")
        #expect(files(in: directory).count == 1)
    }

    @Test func imageCopiedFromExcludedAppIsNotRead() {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil, images: ImageFileStore(directory: tempDirectory()))
        let monitor = makeMonitor(pasteboard, store: store, frontmost: "com.1password.1password")

        pasteboard.copyImage(imageData(.png))
        let decision = monitor.checkForChanges()

        #expect(decision == .skip(.excludedApp))
        #expect(pasteboard.contentReads == 0)
    }

    @Test func withImagesDisabledImageDataIsNeverRead() {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil)
        let monitor = makeMonitor(pasteboard, store: store)

        pasteboard.copyImage(imageData(.png))
        let decision = monitor.checkForChanges()

        #expect(decision == .skip(.unsupported))
        #expect(pasteboard.contentReads == 0)
    }

    @Test func writingAnImageClipMakesItCurrent() async throws {
        let pasteboard = FakePasteboard()
        let store = ClipStore(file: nil, images: ImageFileStore(directory: tempDirectory()))
        let monitor = makeMonitor(pasteboard, store: store)
        let image = try #require(await store.addImage(imageData(.png), sourceAppBundleID: nil))
        store.add(plain: "newer text", rtf: nil, sourceAppBundleID: nil)

        // What ClipListView does on click: write, then mark as Stache's own write.
        pasteboard.copyImage(Data([0]), extraTypes: [ClipboardFilter.internalType])
        monitor.didWrite(clipID: image.id)
        let decision = monitor.checkForChanges()

        #expect(decision == nil)
        #expect(store.currentID == image.id)
    }

    @Test func writerPutsThePNGBackOnThePasteboard() async throws {
        let images = ImageFileStore(directory: tempDirectory())
        let store = ClipStore(file: nil, images: images)
        let png = imageData(.png)
        let clip = try #require(await store.addImage(png, sourceAppBundleID: nil))
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("StacheTests-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }

        ClipboardWriter.copy(clip, plainOnly: false, images: images, to: pasteboard)

        #expect(pasteboard.data(forType: .png) == png)
        #expect(pasteboard.types?.contains(.stacheInternal) == true)
    }
}
