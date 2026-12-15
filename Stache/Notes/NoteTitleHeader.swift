import SwiftUI

/// The open note's title, always shown above its text and editable in place (decision 036).
/// Return, Tab or ↓ moves into the text. ⌘N focuses it for the new note.
struct NoteTitleHeader: View {
    @Environment(NotesLibrary.self) private var library
    @AppStorage(AppSettings.Key.scratchpadFontSize) private var fontSize = AppSettings.defaultFontSize
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            titleField
            Button {
                library.showsMarkdownHelp.toggle()
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 14))
                    .foregroundStyle(library.showsMarkdownHelp ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            }
            .buttonStyle(.plain)
            .help("Markdown help (⌘/)")
            .accessibilityLabel("Markdown help")
        }
        // Lined up with the text below (text view inset 14 + line fragment padding 5).
        .padding(.leading, 19)
        .padding(.trailing, 14)
        .padding(.top, 12)
    }

    private var titleField: some View {
        TextField(NoteItem.untitledLabel, text: title)
            .textFieldStyle(.plain)
            // Same size as a level-1 heading in the text (MarkdownTheme).
            .font(.system(size: (fontSize * 1.6).rounded(), weight: .bold))
            .focused($focused)
            .onSubmit { library.focusEditor() }
            .onKeyPress(keys: [.tab, .downArrow]) { _ in
                library.focusEditor()
                return .handled
            }
            .onChange(of: library.titleFocusRequest) { focused = true }
    }

    private var title: Binding<String> {
        Binding(
            get: { library.selectedNote?.title ?? "" },
            set: { newValue in
                guard let id = library.selectedID else { return }
                library.setTitle(newValue, for: id)
            }
        )
    }
}
