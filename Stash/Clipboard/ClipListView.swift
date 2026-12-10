import SwiftUI

/// Left pane of the drawer: search, privacy card, pinned + recent clips (SPEC §5.4).
struct ClipListView: View {
    @Environment(ClipStore.self) private var store
    @Environment(ClipboardMonitor.self) private var monitor
    @Environment(\.closeDrawer) private var closeDrawer

    @AppStorage(AppSettings.Key.capturePaused) private var capturePaused = false
    @State private var query = ""
    @State private var selection: Clip.ID?
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = store.search(query)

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
                list(items: items)
            }
        }
        .onChange(of: items.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) { self.selection = nil }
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
            Text(query.isEmpty ? "Copied text shows up here" : "No matches")
                .font(.callout)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func list(items: [Clip]) -> some View {
        let pinned = items.filter(\.pinned)
        let recent = items.filter { !$0.pinned }

        return ScrollViewReader { proxy in
            ScrollView {
                // Refresh relative times while visible; nothing renders while the drawer is hidden.
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if !pinned.isEmpty {
                            sectionHeader("Pinned")
                            rows(pinned, now: context.date)
                            sectionHeader("Recent")
                        }
                        rows(recent, now: context.date)
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 8)
                }
            }
            .onChange(of: selection) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo(id) }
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

    private func rows(_ clips: [Clip], now: Date) -> some View {
        ForEach(clips) { clip in
            ClipRow(
                clip: clip,
                isSelected: clip.id == selection,
                now: now,
                onCopy: { plainOnly in copy(clip, plainOnly: plainOnly) },
                onTogglePin: { store.togglePin(clip.id) },
                onDelete: { store.delete(clip.id) }
            )
            .id(clip.id)
        }
    }

    // MARK: - Actions

    private func copy(_ clip: Clip, plainOnly: Bool) {
        ClipboardWriter.copy(clip, plainOnly: plainOnly)
        monitor.ignoreCurrentChange()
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
