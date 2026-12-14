import Foundation
import Observation

/// The clipboard history (decision 020): newest first, max 50 unpinned items plus up to
/// 20 pins, deduplicated by plain text, persisted as JSON with a debounced save.
@Observable
@MainActor
final class ClipStore {
    nonisolated static let maxUnpinned = 50
    nonisolated static let maxPinned = 20

    /// All clips, newest first. Pinned and unpinned are interleaved; use `pinned` / `recent`.
    private(set) var clips: [Clip] = []

    /// The clip that is on the system clipboard right now, if Stache has it (decision 032).
    /// Shown above everything else. `nil` when the clipboard holds something Stache didn't store.
    private(set) var currentID: Clip.ID?

    @ObservationIgnored private let file: ClipFile?
    /// Where image clips live. `nil` disables images (most tests).
    @ObservationIgnored let images: ImageFileStore?
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private let now: () -> Date
    /// Resolves a source app's bundle ID to its display name, for search.
    @ObservationIgnored private let appName: @MainActor (String) -> String?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    /// Serialises image file deletions; tests await it via `settleFileWork()`.
    @ObservationIgnored private var fileTask: Task<Void, Never>?

    init(
        file: ClipFile? = ClipFile(url: ClipFile.defaultURL),
        images: ImageFileStore? = nil,
        saveDelay: Duration = .seconds(1),
        now: @escaping () -> Date = Date.init,
        appName: @escaping @MainActor (String) -> String? = { AppNames.displayName(for: $0) }
    ) {
        self.file = file
        self.images = images
        self.saveDelay = saveDelay
        self.now = now
        self.appName = appName
    }

    /// Location of an image clip's PNG.
    func imageURL(for clip: Clip) -> URL? {
        guard let images, let name = clip.imageFile else { return nil }
        return images.url(for: name)
    }

    var current: Clip? { currentID.flatMap { id in clips.first { $0.id == id } } }

    func setCurrent(_ id: Clip.ID?) {
        if currentID != id { currentID = id }
    }

    var pinned: [Clip] { clips.filter(\.pinned) }
    var recent: [Clip] { clips.filter { !$0.pinned } }

    /// Display order: pinned section first, then recent.
    var ordered: [Clip] { pinned + recent }

    // MARK: - Mutations

    /// Adds a new clip, or moves an existing clip with the same plain text to the top
    /// and refreshes its timestamp.
    @discardableResult
    func add(plain: String, rtf: Data?, sourceAppBundleID: String?) -> Clip {
        if let existing = moveToTop(key: "text:" + plain) { return existing }
        let clip = Clip(plain: plain, rtf: rtf, sourceAppBundleID: sourceAppBundleID, createdAt: now())
        insertNew(clip)
        return clip
    }

    /// Stores a copied image (decision 033): hashes it, and either moves an identical image to
    /// the top or writes a PNG file and adds a new clip. Hashing, converting and writing happen
    /// off the main actor. Returns `nil` when images are disabled or the data isn't an image.
    @discardableResult
    func addImage(_ data: Data, sourceAppBundleID: String?) async -> Clip? {
        guard let images else { return nil }
        let hash = await images.hash(of: data)
        if let existing = moveToTop(key: "image:" + hash) { return existing }
        guard let stored = try? await images.store(data) else { return nil }
        // The same image may have been added while this one was being written.
        if let existing = moveToTop(key: "image:" + hash) {
            removeFiles([stored.fileName])
            return existing
        }
        let clip = Clip(
            plain: "",
            sourceAppBundleID: sourceAppBundleID,
            createdAt: now(),
            imageFile: stored.fileName,
            imageWidth: stored.width,
            imageHeight: stored.height,
            imageHash: hash
        )
        insertNew(clip)
        return clip
    }

    private func moveToTop(key: String) -> Clip? {
        guard let index = clips.firstIndex(where: { $0.dedupeKey == key }) else { return nil }
        var existing = clips.remove(at: index)
        existing.createdAt = now()
        clips.insert(existing, at: 0)
        scheduleSave()
        return existing
    }

    private func insertNew(_ clip: Clip) {
        clips.insert(clip, at: 0)
        trimUnpinned()
        scheduleSave()
    }

    /// Pins or unpins. Returns `false` (and changes nothing) when pinning would exceed `maxPinned`.
    @discardableResult
    func togglePin(_ id: Clip.ID) -> Bool {
        guard let index = clips.firstIndex(where: { $0.id == id }) else { return false }
        if !clips[index].pinned && pinned.count >= Self.maxPinned { return false }
        clips[index].pinned.toggle()
        scheduleSave()
        return true
    }

    /// Replaces a clip's text after editing. Editing works on plain text, so any RTF is dropped.
    /// Another clip with the same text is merged into this one (keeping a pin), so history stays
    /// free of duplicates. Returns `false` when nothing changed.
    @discardableResult
    func updateText(_ id: Clip.ID, to plain: String) -> Bool {
        guard let index = clips.firstIndex(where: { $0.id == id }), !clips[index].isImage,
              clips[index].plain != plain || clips[index].rtf != nil
        else { return false }
        var clip = clips.remove(at: index)
        let duplicates = clips.filter { !$0.isImage && $0.plain == plain }
        clips.removeAll { !$0.isImage && $0.plain == plain }
        clip.plain = plain
        clip.rtf = nil
        clip.createdAt = now()
        clip.pinned = clip.pinned || duplicates.contains(where: \.pinned)
        clips.insert(clip, at: 0)
        scheduleSave()
        return true
    }

    /// "Clear history": removes every unpinned clip. Pins are deliberate and are kept (decision 030).
    func clearHistory() {
        removeFiles(clips.filter { !$0.pinned }.compactMap(\.imageFile))
        clips.removeAll { !$0.pinned }
        if current == nil { currentID = nil }
        scheduleSave()
    }

    func delete(_ id: Clip.ID) {
        removeFiles(clips.filter { $0.id == id }.compactMap(\.imageFile))
        clips.removeAll { $0.id == id }
        if currentID == id { currentID = nil }
        scheduleSave()
    }

    /// Case-insensitive `contains` over the plain text and the source app's name, in display order.
    /// Images have no text, so they only match by app name.
    func search(_ query: String) -> [Clip] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return ordered }
        return ordered.filter { clip in
            if clip.plain.range(of: trimmed, options: .caseInsensitive) != nil { return true }
            guard let bundleID = clip.sourceAppBundleID, let name = appName(bundleID) else { return false }
            return name.range(of: trimmed, options: .caseInsensitive) != nil
        }
    }

    /// Removes the oldest unpinned clips beyond the cap (images count too). Only runs when a clip
    /// is added, so unpinning never makes an item disappear on the spot.
    private func trimUnpinned() {
        var unpinnedCount = clips.count { !$0.pinned }
        var removedFiles: [String] = []
        while unpinnedCount > Self.maxUnpinned,
              let last = clips.lastIndex(where: { !$0.pinned && $0.id != currentID }) {
            if let name = clips[last].imageFile { removedFiles.append(name) }
            clips.remove(at: last)
            unpinnedCount -= 1
        }
        removeFiles(removedFiles)
    }

    /// Deletes image files in the background, in order.
    private func removeFiles(_ names: [String]) {
        guard let images, !names.isEmpty else { return }
        let previous = fileTask
        fileTask = Task {
            await previous?.value
            await images.delete(names)
        }
    }

    /// Waits for pending image file work (tests).
    func settleFileWork() async {
        await fileTask?.value
    }

    // MARK: - Persistence

    /// Loads the saved history, keeping anything captured before loading finished.
    /// Image clips whose file is gone are dropped, and image files no clip uses are removed.
    func load(orphanMinimumAge: TimeInterval = 60) async {
        guard let file else { return }
        var loaded = await file.load()
        if let images {
            let present = await images.existing(Set(loaded.compactMap(\.imageFile)))
            loaded.removeAll { clip in clip.imageFile.map { !present.contains($0) } ?? false }
        } else {
            loaded.removeAll(where: \.isImage)
        }
        let capturedMeanwhile = clips
        let capturedKeys = Set(capturedMeanwhile.map(\.dedupeKey))
        clips = capturedMeanwhile + loaded.filter { !capturedKeys.contains($0.dedupeKey) }
        trimUnpinned()
        await settleFileWork()
        if let images {
            await images.removeOrphans(keeping: Set(clips.compactMap(\.imageFile)), minimumAge: orphanMinimumAge)
        }
    }

    private func scheduleSave() {
        guard file != nil else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay)
            guard !Task.isCancelled else { return }
            await self?.persist()
        }
    }

    /// Writes the current state now (off the main actor).
    func saveNow() async {
        saveTask?.cancel()
        saveTask = nil
        await persist()
    }

    private func persist() async {
        guard let file else { return }
        let snapshot = clips
        try? await file.save(snapshot)
    }

    /// Blocking write for app termination, when a pending debounced save can't finish.
    func saveSynchronously() {
        guard let file, saveTask != nil else { return }
        saveTask?.cancel()
        saveTask = nil
        try? ClipFile.write(clips, to: file.url)
    }
}
