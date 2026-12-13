import SwiftUI

/// Right-hand pane of the drawer: the notes list (collapsible), and the open note's title
/// header above the markdown editor (decision 036).
struct ScratchpadView: View {
    @Environment(NotesLibrary.self) private var library
    @AppStorage(AppSettings.Key.notesSidebarCollapsed) private var collapsed = false

    var body: some View {
        HStack(spacing: 0) {
            if collapsed {
                NotesRail(onExpand: toggleSidebar)
                    .transition(.opacity)
            } else {
                NotesSidebar(onCollapse: toggleSidebar)
                    .frame(width: 210)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
            Divider()
            VStack(spacing: 0) {
                NoteTitleHeader()
                MarkdownTextView(library: library)
            }
            .overlay(alignment: .bottomTrailing) {
                if let error = library.active?.lastError ?? library.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(8)
                }
            }
        }
        .clipped()
    }

    private func toggleSidebar() {
        withAnimation(.easeOut(duration: 0.18)) { collapsed.toggle() }
    }
}
