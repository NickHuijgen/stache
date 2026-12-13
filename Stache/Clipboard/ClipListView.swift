import SwiftUI

/// Left pane of the drawer: search, privacy card, the current clip (editable), pinned + recent clips
/// (SPEC §5.4, decision 032).
struct ClipListView: View {
    @Environment(ClipStore.self) private var store
    @Environment(ClipboardMonitor.self) private var monitor
    @Environment(ClipEditSession.self) private var editSession
    @Environment(\.closeDrawer) private var closeDrawer

    @AppStorage(AppSettings.Key.capturePaused) private var capturePaused = false
    @State private var query = ""
    @State private var selection: Clip.ID?
    /// The image clip shown expanded, at full width and resolution (decision 035).
    @State private var expandedImageID: Clip.ID?
    /// Lets the list jump back to the top when the current clip changes.
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @FocusState private var searchFocused: Bool

    var body: some View {
        let current = store.current
        let others = store.search(query).filter { $0.id != current?.id }
        // Keyboard order: current first, then pinned, then recent.
        let items = (current.map { [$0] } ?? []) + others

        VStack(spacing: 0) {
            searchField(items: items)
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 6)

            if monitor.access != .allowed {
                ClipboardAccessCard(
                    access: monitor.access,
                    onRequestAccess: { monitor.requestAccess() },
                    onOpenSettings: { monitor.openPrivacySettings() },
                    onCheckAgain: { monitor.refreshAccess() }
                )
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }

            if capturePaused {
                HStack(spacing: 6) {
                    Image(systemName: "pause.circle.fill").foregroundStyle(.orange)
                    Text("Capturing paused").font(.callout)
                    Spacer()
                    Button("Resume") { capturePaused = false }
                        .controlSize(.small)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }

            if items.isEmpty {
                emptyState
            } else {
                list(current: current, others: others)
            }
        }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) { self.selection = nil }
        }
        // Something else was copied while editing: the editor follows the clipboard, so stop.
        .onChange(of: store.currentID) { _, id in
            if let editing = editSession.editingID, editing != id { editSession.end() }
        }
    }

    // MARK: - Pieces

    private func searchField(items: [Clip]) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search clipboard", text: $query)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onKeyPress(phases: .down) { press in handleKey(press, items: items) }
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

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: query.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                .font(.title2)
            Text(query.isEmpty ? "Copied text and images show up here" : "No matches")
                .font(.callout)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func list(current: Clip?, others: [Clip]) -> some View {
        let pinned = others.filter(\.pinned)
        let recent = others.filter { !$0.pinned }

        return ScrollViewReader { proxy in
            ScrollView {
                // Refresh relative times while visible; nothing renders while the drawer is hidden.
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    LazyVStack(alignment: .leading, spacing: 3) {
                        if let current {
                            sectionHeader("Current clipboard")
                            currentCard(current, now: context.date)
                                .id(current.id)
                        }
                        if !pinned.isEmpty {
                            sectionHeader("Pinned")
                            rows(pinned, now: context.date)
                        }
                        if !recent.isEmpty {
                            if current != nil || !pinned.isEmpty { sectionHeader("Recent") }
                            rows(recent, now: context.date)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 8)
                }
            }
            .scrollPosition($scrollPosition)
            .onChange(of: selection) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo(id) }
            }
            // A new current clip (clicked, or copied elsewhere) moves to the top of the list:
            // follow it, so a click far down the list doesn't leave you looking at the bottom.
            .onChange(of: store.currentID) { _, id in
                guard id != nil else { return }
                withAnimation(.easeOut(duration: 0.2)) { scrollPosition.scrollTo(edge: .top) }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }

    /// The clip on the clipboard right now: a highlighted row, or the editor while editing.
    @ViewBuilder
    private func currentCard(_ clip: Clip, now: Date) -> some View {
        if editSession.editingID == clip.id {
            VStack(alignment: .leading, spacing: 6) {
                ClipEditor(
                    initialText: clip.plain,
                    monospaced: clip.looksLikeCode,
                    onChange: { editSession.textChanged($0) }
                )
                .frame(height: 130)
                HStack(spacing: 6) {
                    Image(systemName: "pencil").foregroundStyle(.secondary)
                    Text(clip.rtf == nil ? "Edits are copied as you type"
                         : "Edits are copied as you type, without formatting")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Done") { editSession.end() }
                        .controlSize(.small)
                }
                .font(.caption)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor.opacity(0.6)))
        } else {
            ClipRow(
                clip: clip,
                isSelected: clip.id == selection,
                now: now,
                onSelect: { _ in
                    if clip.isImage {
                        // Already on the clipboard: a click only toggles the size.
                        expandedImageID = expandedImageID == clip.id ? nil : clip.id
                    } else {
                        editSession.begin(clip.id)
                    }
                },
                onTogglePin: { store.togglePin(clip.id) },
                onDelete: { store.delete(clip.id) },
                imageURL: store.imageURL(for: clip),
                imageBox: ThumbnailLayout.currentBox,
                imageExpanded: expandedImageID == clip.id
            )
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor.opacity(0.45)))
        }
    }

    private func rows(_ clips: [Clip], now: Date) -> some View {
        ForEach(clips) { clip in
            ClipRow(
                clip: clip,
                isSelected: clip.id == selection,
                now: now,
                onSelect: { plainOnly in select(clip, plainOnly: plainOnly) },
                onTogglePin: { store.togglePin(clip.id) },
                onDelete: { store.delete(clip.id) },
                imageURL: store.imageURL(for: clip),
                imageExpanded: expandedImageID == clip.id
            )
            .id(clip.id)
        }
    }

    // MARK: - Actions

    /// Click: put the clip on the clipboard, make it current and open it for editing.
    /// The drawer stays open (decision 032).
    /// Images are copied and made current, have no editor (decision 033), and expand to full
    /// width and resolution; clicking an expanded image shrinks it again (decision 035).
    private func select(_ clip: Clip, plainOnly: Bool) {
        // Finish a running edit first, so its pending text can't overwrite this copy afterwards.
        editSession.end()
        ClipboardWriter.copy(clip, plainOnly: plainOnly, images: store.images)
        monitor.didWrite(clipID: clip.id)
        selection = nil
        if clip.isImage {
            expandedImageID = expandedImageID == clip.id ? nil : clip.id
        } else {
            expandedImageID = nil
            editSession.begin(clip.id)
        }
    }

    /// Return / ⌘1–9: copy and close, for pasting straight away.
    private func copy(_ clip: Clip, plainOnly: Bool) {
        editSession.end()
        ClipboardWriter.copy(clip, plainOnly: plainOnly, images: store.images)
        monitor.didWrite(clipID: clip.id)
        closeDrawer()
    }

    private func handleKey(_ press: KeyPress, items: [Clip]) -> KeyPress.Result {
        let command = press.modifiers.contains(.command)
        let selectedIndex = selection.flatMap { id in items.firstIndex { $0.id == id } }

        switch press.key {
        case .downArrow:
            guard !items.isEmpty else { return .ignored }
            let next = selectedIndex.map { min($0 + 1, items.count - 1) } ?? 0
            selection = items[next].id
            return .handled
        case .upArrow:
            guard !items.isEmpty else { return .ignored }
            let previous = selectedIndex.map { max($0 - 1, 0) } ?? 0
            selection = items[previous].id
            return .handled
        case .return:
            guard let clip = selectedIndex.map({ items[$0] }) ?? items.first else { return .ignored }
            copy(clip, plainOnly: press.modifiers.contains(.option))
            return .handled
        case .delete where command:
            // In the search field, ⌘⌫ only deletes a clip once something is selected.
            guard let index = selectedIndex else { return .ignored }
            let id = items[index].id
            let neighbour = items.indices.contains(index + 1) ? items[index + 1].id
                : (index > 0 ? items[index - 1].id : nil)
            store.delete(id)
            selection = neighbour
            return .handled
        default:
            break
        }

        guard command else { return .ignored }
        if press.characters == "p", let index = selectedIndex {
            store.togglePin(items[index].id)
            return .handled
        }
        if let digit = Int(press.characters), (1...9).contains(digit) {
            guard items.indices.contains(digit - 1) else { return .handled }
            copy(items[digit - 1], plainOnly: press.modifiers.contains(.option))
            return .handled
        }
        return .ignored
    }
}
