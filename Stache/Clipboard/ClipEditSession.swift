import Foundation
import Observation

/// Live editing of the current clip (decision 032): typing updates the history entry and the
/// system clipboard after a short pause, so ⌘V always pastes what the editor shows.
@Observable
@MainActor
final class ClipEditSession {
    nonisolated static let defaultDebounce: Duration = .milliseconds(300)

    /// The clip open in the editor, if any.
    private(set) var editingID: Clip.ID?

    @ObservationIgnored private let store: ClipStore
    @ObservationIgnored private let write: @MainActor (_ text: String, _ clipID: Clip.ID) -> Void
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private var pending: (id: Clip.ID, text: String)?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// - Parameter write: puts the edited text on the clipboard and marks the clip current.
    init(
        store: ClipStore,
        debounce: Duration = defaultDebounce,
        write: @escaping @MainActor (_ text: String, _ clipID: Clip.ID) -> Void
    ) {
        self.store = store
        self.debounce = debounce
        self.write = write
    }

    func begin(_ id: Clip.ID) {
        guard editingID != id else { return }
        flush()
        editingID = id
    }

    /// Ends editing (Done, drawer closed, clipboard changed elsewhere), applying pending text.
    func end() {
        flush()
        editingID = nil
    }

    func textChanged(_ text: String) {
        guard let id = editingID else { return }
        pending = (id, text)
        task?.cancel()
        task = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    /// Applies pending text now.
    func flush() {
        task?.cancel()
        task = nil
        guard let (id, text) = pending else { return }
        pending = nil
        // An emptied editor never empties the clipboard or the history entry.
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard store.updateText(id, to: text) else { return }
        write(text, id)
    }
}
