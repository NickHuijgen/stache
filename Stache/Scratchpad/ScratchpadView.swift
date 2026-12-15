import SwiftUI

/// Right-hand pane of the drawer: the notes list (collapsible), and the open note's title
/// header above the markdown editor (decision 036).
struct ScratchpadView: View {
    @Environment(NotesLibrary.self) private var library
    @AppStorage(AppSettings.Key.notesSidebarCollapsed) private var collapsed = false

    var body: some View {
        HStack(spacing: 0) {
            // Both stay in the view tree; the column's width animates between them while they
            // cross-fade (decision 044). Animating on the value, not with `withAnimation`,
            // because the setting changes through UserDefaults (also from ⌥⌘S), which a
            // `withAnimation` transaction doesn't reach.
            ZStack(alignment: .topLeading) {
                NotesSidebar(onCollapse: toggleSidebar)
                    .frame(width: Self.sidebarWidth)
                    .opacity(collapsed ? 0 : 1)
                    .allowsHitTesting(!collapsed)
                NotesRail(onExpand: toggleSidebar)
                    .opacity(collapsed ? 1 : 0)
                    .allowsHitTesting(collapsed)
            }
            .frame(width: collapsed ? NotesRail.width : Self.sidebarWidth, alignment: .leading)
            .clipped()
            Divider()
            VStack(spacing: 0) {
                NoteTitleHeader()
                MarkdownTextView(library: library)
            }
            .overlay(alignment: .topTrailing) {
                if library.showsMarkdownHelp {
                    MarkdownHelp { library.showsMarkdownHelp = false }
                        .padding(.top, 40)
                        .padding([.trailing, .bottom], 10)
                }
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
        // On the whole row, so the editor slides along with the sidebar's edge.
        .animation(.easeInOut(duration: 0.2), value: collapsed)
    }

    static let sidebarWidth: CGFloat = 210

    private func toggleSidebar() {
        collapsed.toggle()
    }
}
