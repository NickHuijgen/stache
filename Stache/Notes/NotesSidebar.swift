import SwiftUI

/// The notes list beside the editor: one row per note, like Apple Notes (decision 036).
/// Click opens a note; double-click or Rename edits its title; drag reorders.
/// Pinned notes sit in their own section on top; the search field filters by title or exact ID
/// (decision 042).
///
/// A hand-built list rather than `List`: in the drawer panel `List` didn't reliably redraw
/// changed rows, its double-click action never fired, and dropping above the first row
/// moved the note to the bottom.
struct NotesSidebar: View {
    @Environment(NotesLibrary.self) private var library
    let onCollapse: () -> Void
    /// The note being dragged; reordering happens live as it passes over other rows.
    @State private var dragging: UUID?
    @State private var query = ""

    var body: some View {
        let results = library.search(query)
        VStack(spacing: 0) {
            NotesToolbar(axis: .horizontal, sidebarShown: true, onToggleSidebar: onCollapse) {
                query = ""
                library.createNote()
            }
            .padding(.horizontal, NotesToolbar.inset)
            .padding(.top, 10)
            .padding(.bottom, 6)

            NotesSearchField(query: $query, results: results)
                .padding(.horizontal, 8)
                .padding(.bottom, 6)

            if results.isEmpty {
                Text("No matches")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list(results)
            }
        }
    }

    private func list(_ results: [NoteItem]) -> some View {
        let pinned = results.filter(\.pinned)
        let others = results.filter { !$0.pinned }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                if !pinned.isEmpty {
                    sectionHeader("Pinned")
                    rows(pinned)
                }
                if !others.isEmpty {
                    if !pinned.isEmpty { sectionHeader("Notes") }
                    rows(others)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        // A drop between or below rows ends the drag where the note already is.
        .onDrop(of: [.text], delegate: NoteDropDelegate(target: nil, library: library, dragging: $dragging))
    }

    private func rows(_ notes: [NoteItem]) -> some View {
        ForEach(notes) { note in
            NoteRow(
                note: note,
                now: Date(),
                isSelected: note.id == library.selectedID,
                isRenaming: note.id == library.renamingID
            )
            .onDrag {
                // Reordering a filtered list would be confusing: only drag the full list.
                if query.isEmpty { dragging = note.id }
                return NSItemProvider(object: note.id.uuidString as NSString)
            }
            .onDrop(of: [.text], delegate: NoteDropDelegate(target: note.id, library: library,
                                                             dragging: $dragging))
        }
    }

    /// Same style as the clipboard's section headers.
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }
}

/// Filters the notes list by title, or by an exact note ID (decision 042). Same look as the
/// clipboard search. ↑/↓ open the previous/next match, Return moves into the open note.
private struct NotesSearchField: View {
    @Environment(NotesLibrary.self) private var library
    @Binding var query: String
    let results: [NoteItem]

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search notes", text: $query)
                .textFieldStyle(.plain)
                .onKeyPress(phases: .down) { press in handleKey(press) }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7).fill(.quaternary.opacity(0.6)))
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isEmpty, !results.isEmpty else { return .ignored }
        let current = results.firstIndex { $0.id == library.selectedID }
        switch press.key {
        case .downArrow:
            let next = current.map { min($0 + 1, results.count - 1) } ?? 0
            library.select(results[next].id)
            return .handled
        case .upArrow:
            let previous = current.map { max($0 - 1, 0) } ?? 0
            library.select(results[previous].id)
            return .handled
        case .return:
            library.select(results[current ?? 0].id, focusEditor: true)
            return .handled
        default:
            return .ignored
        }
    }
}

/// Live reordering: entering another row moves the dragged note to that row's place.
/// Leaving the list (e.g. above the first row) keeps the order reached so far.
private struct NoteDropDelegate: DropDelegate {
    let target: UUID?
    let library: NotesLibrary
    @Binding var dragging: UUID?

    func validateDrop(info: DropInfo) -> Bool { dragging != nil }

    func dropEntered(info: DropInfo) {
        guard let target, let dragging, dragging != target else { return }
        withAnimation(.easeOut(duration: 0.12)) { library.move(dragging, to: target) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

/// The toggle and New Note buttons. They sit in the same place whether the sidebar is shown
/// (in its header) or collapsed (in the rail), so the toggle never moves under the pointer.
/// Every button has the same fixed frame: icons differ in size, and without it the toggle sat
/// a point lower in the header (centred against the taller pencil) than in the rail, and the
/// pencil looked off-centre in the rail.
struct NotesToolbar: View {
    let axis: Axis
    let sidebarShown: Bool
    /// A dot on the toggle while the list is hidden and holds a new note (decision 038).
    var hasNewNotes = false
    let onToggleSidebar: () -> Void
    let onNewNote: () -> Void

    var body: some View {
        let layout = axis == .horizontal
            ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 6))
        layout {
            Button(action: onToggleSidebar) {
                Image(systemName: "sidebar.left")
                    .overlay(alignment: .topTrailing) {
                        if hasNewNotes {
                            Circle().fill(Color.accentColor).frame(width: 6, height: 6).offset(x: 3, y: -2)
                        }
                    }
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .contentShape(Rectangle())
            }
            .help(sidebarShown ? "Hide notes list (⌥⌘S)" : "Show notes list (⌥⌘S)")

            if axis == .horizontal { Spacer() }

            Button(action: onNewNote) {
                Image(systemName: "square.and.pencil")
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .contentShape(Rectangle())
            }
            .help("New note (⌘N)")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 14))
        .foregroundStyle(.secondary)
    }

    static let buttonSize: CGFloat = 22
    /// Inset of the buttons from the sidebar's leading edge, in the header and in the rail.
    /// With the 22 pt frame this centres them on the 38 pt rail, like the note tiles.
    static let inset: CGFloat = 8
}

/// Collapsed sidebar: a slim rail with the same two buttons, and every note as a small tile
/// with its title's first letter (decision 044): pins first, the open note highlighted, a dot
/// for new notes, the title on hover. Click opens the note.
struct NotesRail: View {
    @Environment(NotesLibrary.self) private var library
    let onExpand: () -> Void

    static let width: CGFloat = 38

    var body: some View {
        let pinned = library.notes.filter(\.pinned)
        let others = library.notes.filter { !$0.pinned }
        VStack(spacing: 10) {
            // Same insets as the sidebar header, so the toggle stays exactly in place.
            NotesToolbar(axis: .vertical, sidebarShown: false,
                         hasNewNotes: library.notes.contains(where: \.isNew), onToggleSidebar: onExpand) {
                library.createNote()
            }
            .padding(.leading, NotesToolbar.inset)
            .frame(maxWidth: .infinity, alignment: .leading)

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(pinned) { NoteTile(note: $0) }
                    if !pinned.isEmpty && !others.isEmpty {
                        Divider().frame(width: 18).padding(.vertical, 2)
                    }
                    ForEach(others) { NoteTile(note: $0) }
                }
                // Full rail width and a little top room: the "new" dot sits just outside a
                // tile's corner, and the scroll view clipped it to the tiles' bounds.
                .frame(maxWidth: .infinity)
                .padding(.top, 3)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
        .padding(.top, 10)
        .frame(width: Self.width)
    }
}

/// One note in the collapsed rail.
private struct NoteTile: View {
    @Environment(NotesLibrary.self) private var library
    let note: NoteItem
    @State private var hovering = false

    private var isSelected: Bool { note.id == library.selectedID }

    var body: some View {
        Text(Self.initial(of: note))
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(note.isUntitled ? .secondary : .primary)
            .frame(width: 26, height: 26)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.22)
                          : hovering ? Color.primary.opacity(0.1) : Color.primary.opacity(0.05))
            )
            .overlay(alignment: .topTrailing) {
                if note.isNew {
                    Circle().fill(Color.accentColor).frame(width: 6, height: 6).offset(x: 2, y: -2)
                }
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onTapGesture { library.select(note.id, focusEditor: true) }
            .help(note.isUntitled ? NoteItem.untitledLabel : note.title)
    }

    /// The title's first letter or emoji, uppercased; "·" for an untitled note.
    static func initial(of note: NoteItem) -> String {
        guard let first = note.title.first(where: { !$0.isWhitespace }) else { return "·" }
        return String(first).uppercased()
    }
}

struct NoteRow: View {
    @Environment(NotesLibrary.self) private var library
    let note: NoteItem
    let now: Date
    let isSelected: Bool
    let isRenaming: Bool

    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if isRenaming {
                NoteRenameField(note: note)
            } else {
                HStack(spacing: 5) {
                    if note.isNew {
                        // Added or changed by the `stache` command; cleared when opened (decision 038).
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 7, height: 7)
                            .help("New: not opened yet")
                    }
                    Text(note.isUntitled ? NoteItem.untitledLabel : note.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(note.isUntitled ? .secondary : .primary)
                        .lineLimit(1)
                }
                // Room for the pin button, so it never covers the title.
                .padding(.trailing, hovering ? 22 : 0)
            }
            HStack(spacing: 6) {
                Text(NoteDateText.string(for: note.modified, now: now))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                Text(note.preview.isEmpty ? "No additional text" : note.preview)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isSelected ? Color.accentColor.opacity(0.22)
                      : hovering ? Color.primary.opacity(0.06) : Color.clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7))
        // Double-click renames. The single click is simultaneous, so it opens the note
        // immediately instead of waiting to see whether a second click follows.
        .gesture(TapGesture(count: 2).onEnded { library.renamingID = note.id },
                 including: isRenaming ? .subviews : .all)
        .simultaneousGesture(TapGesture().onEnded {
            guard !isRenaming else { return }
            library.select(note.id, focusEditor: true)
        })
        // The pin button is layered on top of the row, outside its tap gestures: inside them,
        // a click on it also opened the note (simultaneous tap) and waited for the double-click
        // interval before firing.
        .overlay(alignment: .topTrailing) {
            if hovering && !isRenaming {
                pinButton.padding(.top, 3).padding(.trailing, 3)
            }
        }
        // After the overlay, so moving onto the button doesn't count as leaving the row.
        .onHover { hovering = $0 }
        .contextMenu {
            Button(note.pinned ? "Unpin" : "Pin") { togglePin() }
                .disabled(!canToggleMenuPin)
            Button("Rename") { library.renamingID = note.id }
            Divider()
            Button("Move to Trash", role: .destructive) { library.delete(note.id) }
        }
    }
}

extension NoteRow {
    /// Pinning is refused at `NotesLibrary.maxPinned`, like clips.
    fileprivate var canToggleMenuPin: Bool {
        note.pinned || library.pinnedCount < NotesLibrary.maxPinned
    }

    /// Moves the note between sections with a short animation, so you can see where it went.
    fileprivate func togglePin() {
        withAnimation(.easeOut(duration: 0.15)) { _ = library.togglePin(note.id) }
    }

    /// Shown on hover, like the clipboard rows' pin button.
    fileprivate var pinButton: some View {
        Button(action: togglePin) {
            Image(systemName: note.pinned ? "pin.slash" : "pin")
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.system(size: 12))
        .disabled(!canToggleMenuPin)
        .help(note.pinned ? "Unpin" : canToggleMenuPin ? "Pin" : "At most \(NotesLibrary.maxPinned) pinned notes")
    }
}

/// Inline title editor in a sidebar row. The title updates as you type; Return moves into
/// the note, and clicking elsewhere just ends editing.
private struct NoteRenameField: View {
    @Environment(NotesLibrary.self) private var library
    let note: NoteItem
    @FocusState private var focused: Bool

    var body: some View {
        TextField(NoteItem.untitledLabel, text: Binding(
            get: { note.title },
            set: { library.setTitle($0, for: note.id) }
        ))
        .textFieldStyle(.plain)
        .font(.body.weight(.semibold))
        .focused($focused)
        .task { focused = true }
        .onSubmit {
            library.renamingID = nil
            library.focusEditor()
        }
        .onChange(of: focused) { wasFocused, isFocused in
            if wasFocused, !isFocused, library.renamingID == note.id { library.renamingID = nil }
        }
    }
}

/// Short modification dates, as in Apple Notes: a time today, "Yesterday", a weekday
/// within the last week, otherwise the date.
enum NoteDateText {
    static func string(for date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        let startOfToday = calendar.startOfDay(for: now)
        if let weekAgo = calendar.date(byAdding: .day, value: -6, to: startOfToday), date >= weekAgo, date < now {
            return date.formatted(.dateTime.weekday(.wide))
        }
        return date.formatted(date: .numeric, time: .omitted)
    }
}
