import SwiftUI

/// The notes list beside the editor: one row per note, like Apple Notes (decision 036).
/// Click opens a note; double-click or Rename edits its title; drag reorders.
///
/// A hand-built list rather than `List`: in the drawer panel `List` didn't reliably redraw
/// changed rows, its double-click action never fired, and dropping above the first row
/// moved the note to the bottom.
struct NotesSidebar: View {
    @Environment(NotesLibrary.self) private var library
    let onCollapse: () -> Void
    /// The note being dragged; reordering happens live as it passes over other rows.
    @State private var dragging: UUID?

    var body: some View {
        VStack(spacing: 0) {
            NotesToolbar(axis: .horizontal, sidebarShown: true, onToggleSidebar: onCollapse) {
                library.createNote()
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(library.notes) { note in
                        NoteRow(
                            note: note,
                            now: Date(),
                            isSelected: note.id == library.selectedID,
                            isRenaming: note.id == library.renamingID
                        )
                        .onDrag {
                            dragging = note.id
                            return NSItemProvider(object: note.id.uuidString as NSString)
                        }
                        .onDrop(of: [.text], delegate: NoteDropDelegate(target: note.id, library: library,
                                                                         dragging: $dragging))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            // A drop between or below rows ends the drag where the note already is.
            .onDrop(of: [.text], delegate: NoteDropDelegate(target: nil, library: library, dragging: $dragging))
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
struct NotesToolbar: View {
    let axis: Axis
    let sidebarShown: Bool
    /// A dot on the toggle while the list is hidden and holds a new note (decision 038).
    var hasNewNotes = false
    let onToggleSidebar: () -> Void
    let onNewNote: () -> Void

    var body: some View {
        let layout = axis == .horizontal
            ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 10))
        layout {
            Button(action: onToggleSidebar) {
                Image(systemName: "sidebar.left")
                    .overlay(alignment: .topTrailing) {
                        if hasNewNotes {
                            Circle().fill(Color.accentColor).frame(width: 6, height: 6).offset(x: 3, y: -2)
                        }
                    }
            }
            .help(sidebarShown ? "Hide notes list (⌥⌘S)" : "Show notes list (⌥⌘S)")

            if axis == .horizontal { Spacer() }

            Button(action: onNewNote) {
                Image(systemName: "square.and.pencil")
            }
            .help("New note (⌘N)")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 14))
        .foregroundStyle(.secondary)
    }
}

/// Collapsed sidebar: a slim rail with the same two buttons.
struct NotesRail: View {
    @Environment(NotesLibrary.self) private var library
    let onExpand: () -> Void

    var body: some View {
        // Same insets as the sidebar header, so the toggle stays exactly in place.
        VStack(alignment: .leading) {
            NotesToolbar(axis: .vertical, sidebarShown: false,
                         hasNewNotes: library.notes.contains(where: \.isNew), onToggleSidebar: onExpand) {
                library.createNote()
            }
            Spacer()
        }
        .padding(.top, 10)
        .padding(.leading, 10)
        .frame(width: 38, alignment: .leading)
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
        .onHover { hovering = $0 }
        // Double-click renames. The single click is simultaneous, so it opens the note
        // immediately instead of waiting to see whether a second click follows.
        .gesture(TapGesture(count: 2).onEnded { library.renamingID = note.id },
                 including: isRenaming ? .subviews : .all)
        .simultaneousGesture(TapGesture().onEnded {
            guard !isRenaming else { return }
            library.select(note.id, focusEditor: true)
        })
        .contextMenu {
            Button("Rename") { library.renamingID = note.id }
            Divider()
            Button("Move to Trash", role: .destructive) { library.delete(note.id) }
        }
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
