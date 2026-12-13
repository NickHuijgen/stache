import Foundation
import Observation

/// A note as the sidebar and the title header show it.
struct NoteItem: Identifiable, Equatable, Sendable {
    let id: UUID
    /// "" when untitled.
    var title: String
    var preview: String
    var modified: Date

    var isUntitled: Bool { title.allSatisfy(\.isWhitespace) }

    /// What a note without a title is called everywhere: the sidebar, the header's
    /// placeholder and a trashed file's name, so they always match.
    static let untitledLabel = "(untitled)"
}

/// The editor that shows the open note's body (the scratchpad's text view). The library drives
/// it directly, so switching notes happens in one main-actor step and no keystroke can land in
/// the wrong note.
@MainActor
protocol NoteEditor: AnyObject {
    /// Shows `document`, detaching the previous one (which keeps its final text).
    func show(_ document: ScratchpadDocument, selection: NSRange?)
    var selectedRange: NSRange { get }
    func focus()
}

/// All notes (the sidebar tabs) and the one open in the editor (decision 036).
///
/// Each note's body is a markdown file in the notes folder; titles, order and the selection
/// live in `index.json`. Only the open note has a `ScratchpadDocument` (and so a file watcher).
@MainActor
@Observable
final class NotesLibrary {
    /// Sidebar order: new notes on top, reorderable by dragging.
    private(set) var notes: [NoteItem] = []
    private(set) var selectedID: UUID?
    /// The document of the note open in the editor (lags `selectedID` while a note loads).
    private(set) var active: ScratchpadDocument?
    /// The note whose title is being edited in the sidebar.
    var renamingID: UUID?
    /// Bumped to ask the title header to take focus (new note).
    private(set) var titleFocusRequest = 0
    private(set) var lastError: String?

    @ObservationIgnored weak var editor: NoteEditor?
    @ObservationIgnored let folder: NotesFolder
    @ObservationIgnored var watchFiles = true
    @ObservationIgnored var indexSaveDelay: Duration = .milliseconds(500)

    @ObservationIgnored private let legacyURL: URL?
    /// Until `load()` has read the folder, `notes` is empty: nothing may write the index then,
    /// or a quit during launch would wipe every title and the order.
    @ObservationIgnored private(set) var isLoaded = false
    @ObservationIgnored private var activeID: UUID?
    @ObservationIgnored private var selections: [UUID: NSRange] = [:]
    @ObservationIgnored private var switchTask: Task<Void, Never>?
    @ObservationIgnored private var indexSaveTask: Task<Void, Never>?

    init(
        directory: URL = NotesFolder.defaultDirectory,
        legacyURL: URL? = ScratchpadDocument.legacyURL,
        trashDirectory: URL? = nil
    ) {
        folder = NotesFolder(directory: directory, trashDirectory: trashDirectory)
        self.legacyURL = legacyURL
    }

    var selectedNote: NoteItem? { notes.first { $0.id == selectedID } }

    // MARK: - Loading

    /// Reads the folder (moving the old scratchpad in on first launch) and opens the selected note.
    func load() async {
        var index = await folder.readIndex()
        if index == nil, let legacyURL {
            do {
                if let id = try await folder.adoptLegacyFile(at: legacyURL) {
                    index = NotesIndex(order: [id], selected: id)
                }
            } catch {
                lastError = "Couldn't move the scratchpad into Notes: \(error.localizedDescription)"
            }
        }
        let titled = Set((index?.titles ?? [:]).keys.compactMap(UUID.init(uuidString:)))
        let files = await folder.readNotes(titled: titled)
        notes = Self.ordered(files, index: index ?? NotesIndex())
        if notes.isEmpty { notes = [Self.emptyNote()] }
        isLoaded = true
        let selected = index?.selected.flatMap { id in notes.contains { $0.id == id } ? id : nil } ?? notes[0].id
        selectedID = selected
        await open(selected)
        // Written now, not debounced: titles adopted from headings exist only here until it is.
        if index != self.index || !FileManager.default.fileExists(atPath: folder.indexURL.path) {
            await writeIndex()
        }
    }

    /// Notes in index order with their titles; files missing from the index (added elsewhere)
    /// come first, newest first.
    nonisolated static func ordered(_ files: [NoteFileInfo], index: NotesIndex) -> [NoteItem] {
        let byID = Dictionary(files.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let known = Set(index.order)
        let extra = files.filter { !known.contains($0.id) }.sorted { $0.modified > $1.modified }
        var seen = Set<UUID>()
        let indexed = index.order.compactMap { id in seen.insert(id).inserted ? byID[id] : nil }
        return (extra + indexed).map {
            NoteItem(id: $0.id, title: $0.adoptedTitle ?? index.title(for: $0.id) ?? "",
                     preview: $0.preview, modified: $0.modified)
        }
    }

    private static func emptyNote() -> NoteItem {
        NoteItem(id: UUID(), title: "", preview: "", modified: Date())
    }

    // MARK: - Switching

    /// Opens a note in the editor. `focusEditor` moves the cursor into it once it's shown.
    func select(_ id: UUID, focusEditor: Bool = false) {
        guard notes.contains(where: { $0.id == id }) else { return }
        guard id != selectedID else {
            if focusEditor { editor?.focus() }
            return
        }
        if renamingID != id { renamingID = nil }
        rememberSelection()
        selectedID = id
        scheduleIndexSave()
        switchTask = Task { [weak self] in
            await self?.open(id)
            if focusEditor, self?.selectedID == id { self?.editor?.focus() }
        }
    }

    func selectNext() { step(1) }
    func selectPrevious() { step(-1) }

    /// Waits until the note being opened (if any) is in the editor. For tests.
    func waitUntilOpened() async {
        await switchTask?.value
    }

    private func step(_ offset: Int) {
        guard notes.count > 1, let index = notes.firstIndex(where: { $0.id == selectedID }) else { return }
        let next = (index + offset + notes.count) % notes.count
        select(notes[next].id, focusEditor: true)
    }

    /// Loads `id` and swaps it into the editor, then saves (or cleans up) the note it replaces.
    private func open(_ id: UUID) async {
        let document = ScratchpadDocument(fileURL: folder.fileURL(for: id))
        document.onSaved = { [weak self] text in self?.noteSaved(id, text: text) }
        await document.start(watch: watchFiles)
        guard selectedID == id, activeID != id else {
            document.stop()
            return
        }
        let previous = active
        active = document
        activeID = id
        editor?.show(document, selection: selections[id])
        guard let previous else { return }
        previous.stop()
        await previous.save()
    }

    /// Called by the editor once it exists, to show whatever note is open.
    func attach(_ editor: NoteEditor) {
        self.editor = editor
        if let active, let activeID { editor.show(active, selection: selections[activeID]) }
    }

    func focusEditor() {
        editor?.focus()
    }

    private func rememberSelection() {
        if let activeID, let editor { selections[activeID] = editor.selectedRange }
    }

    // MARK: - Editing

    /// A new, empty note on top of the list, opened with its title field focused.
    /// An empty note already on top is reused instead of stacking empty ones.
    func createNote() {
        let id: UUID
        if let first = notes.first, isEmpty(first) {
            id = first.id
        } else {
            let note = Self.emptyNote()
            notes.insert(note, at: 0)
            id = note.id
            // Empty notes are kept, so give it a file now: it must survive a relaunch.
            Task { [folder] in try? await folder.createIfMissing(id) }
        }
        renamingID = nil
        select(id)
        titleFocusRequest += 1
    }

    private func isEmpty(_ note: NoteItem) -> Bool {
        guard note.isUntitled else { return false }
        if note.id == activeID, let active { return active.currentText.allSatisfy(\.isWhitespace) }
        return note.preview.isEmpty
    }

    /// Sets a note's title (live, from the header or the sidebar). Saved with the index.
    func setTitle(_ title: String, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let clean = NoteSummary.cleanTitle(title)
        guard notes[index].title != clean else { return }
        notes[index].title = clean
        notes[index].modified = Date()
        scheduleIndexSave()
        if !clean.isEmpty {
            Task { [folder] in try? await folder.createIfMissing(id) }
        }
    }

    /// Live preview while typing (the editor calls this per keystroke with the preview of the
    /// text's first lines). Only touches the sidebar when the preview actually changed.
    func activeTextChanged(preview: String) {
        guard let activeID, let index = notes.firstIndex(where: { $0.id == activeID }),
              notes[index].preview != preview else { return }
        notes[index].preview = preview
    }

    private func noteSaved(_ id: UUID, text: String) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].preview = NoteSummary.preview(of: text)
        notes[index].modified = Date()
    }

    /// Moves the note to the Trash as `<Title>.md`, with its title as the first line, so Put
    /// Back in Finder restores it (decision 036). Deleting the last note leaves one empty note.
    @discardableResult
    func delete(_ id: UUID) -> Task<Void, Never>? {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return nil }
        if renamingID == id { renamingID = nil }
        let title = notes[index].title
        // The open note may have typing that isn't saved yet: keep it in the trashed file.
        let liveText = id == activeID ? active?.currentText : nil
        if id == selectedID {
            if notes.count == 1 { notes.append(Self.emptyNote()) }
            let neighbour = notes.indices.contains(index + 1) ? notes[index + 1] : notes[index - 1]
            if id == activeID { active?.discard() }
            select(neighbour.id)
        }
        notes.remove(at: index)
        selections[id] = nil
        scheduleIndexSave()
        return Task { [weak self, folder] in
            do {
                try await folder.trash(id, title: title, text: liveText)
            } catch {
                self?.lastError = "Couldn't move the note to the Trash: \(error.localizedDescription)"
            }
        }
    }

    /// Drag to reorder: puts `id` where `target` is (the rows in between shift by one).
    func move(_ id: UUID, to target: UUID) {
        guard id != target,
              let from = notes.firstIndex(where: { $0.id == id }),
              let to = notes.firstIndex(where: { $0.id == target })
        else { return }
        notes.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
        scheduleIndexSave()
    }

    // MARK: - Saving

    var index: NotesIndex {
        NotesIndex(
            order: notes.map(\.id),
            selected: selectedID,
            titles: Dictionary(uniqueKeysWithValues: notes.map { ($0.id.uuidString, $0.title) })
        )
    }

    /// Drawer closed: save the open note and the index now.
    func save() async {
        renamingID = nil
        await active?.save()
        indexSaveTask?.cancel()
        await writeIndex()
    }

    /// App quit: blocking writes, because async ones wouldn't finish.
    func saveSynchronously() {
        active?.saveSynchronously()
        indexSaveTask?.cancel()
        guard isLoaded else { return }
        try? NotesFolder.writeIndexBlocking(index, to: folder.indexURL)
    }

    private func scheduleIndexSave() {
        indexSaveTask?.cancel()
        let delay = indexSaveDelay
        indexSaveTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.writeIndex()
        }
    }

    private func writeIndex() async {
        guard isLoaded else { return }
        do {
            try await folder.writeIndex(index)
        } catch {
            lastError = "Couldn't save the notes list: \(error.localizedDescription)"
        }
    }
}
