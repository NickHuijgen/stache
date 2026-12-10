import Foundation
import Observation

/// The clipboard history (SPEC §5.3): newest first, max 50 unpinned items plus up to
/// 20 pins, deduplicated by plain text, persisted as JSON with a debounced save.
@Observable
@MainActor
final class ClipStore {
    nonisolated static let maxUnpinned = 50
    nonisolated static let maxPinned = 20

    /// All clips, newest first. Pinned and unpinned are interleaved; use `pinned` / `recent`.
    private(set) var clips: [Clip] = []

    /// The clip that is on the system clipboard right now, if Stash has it (decision 032).
    /// Shown above everything else. `nil` when the clipboard holds something Stash didn't store.
    private(set) var currentID: Clip.ID?

    @ObservationIgnored private let file: ClipFile?
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init(
        file: ClipFile? = ClipFile(url: ClipFile.defaultURL),
        saveDelay: Duration = .seconds(1),
        now: @escaping () -> Date = Date.init
    ) {
        self.file = file
        self.saveDelay = saveDelay
        self.now = now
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
        if let index = clips.firstIndex(where: { $0.plain == plain }) {
            var existing = clips.remove(at: index)
            existing.createdAt = now()
            clips.insert(existing, at: 0)
            scheduleSave()
            return existing
        }
        let clip = Clip(plain: plain, rtf: rtf, sourceAppBundleID: sourceAppBundleID, createdAt: now())
        clips.insert(clip, at: 0)
        trimUnpinned()
        scheduleSave()
        return clip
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
        guard let index = clips.firstIndex(where: { $0.id == id }),
              clips[index].plain != plain || clips[index].rtf != nil
        else { return false }
        var clip = clips.remove(at: index)
        let duplicates = clips.filter { $0.plain == plain }
        clips.removeAll { $0.plain == plain }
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
        clips.removeAll { !$0.pinned }
        if current == nil { currentID = nil }
        scheduleSave()
    }

    func delete(_ id: Clip.ID) {
        clips.removeAll { $0.id == id }
        if currentID == id { currentID = nil }
        scheduleSave()
    }

    /// Case-insensitive `contains` over the plain text, in display order.
    func search(_ query: String) -> [Clip] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return ordered }
        return ordered.filter { $0.plain.range(of: trimmed, options: .caseInsensitive) != nil }
    }

    /// Removes the oldest unpinned clips beyond the cap. Only runs when a clip is added,
    /// so unpinning never makes an item disappear on the spot.
    private func trimUnpinned() {
        var unpinnedCount = clips.count { !$0.pinned }
        while unpinnedCount > Self.maxUnpinned,
              let last = clips.lastIndex(where: { !$0.pinned && $0.id != currentID }) {
            clips.remove(at: last)
            unpinnedCount -= 1
        }
    }

    // MARK: - Persistence

    /// Loads the saved history, keeping anything captured before loading finished.
    func load() async {
        guard let file else { return }
        let loaded = await file.load()
        let capturedMeanwhile = clips
        let capturedTexts = Set(capturedMeanwhile.map(\.plain))
        clips = capturedMeanwhile + loaded.filter { !capturedTexts.contains($0.plain) }
        trimUnpinned()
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
