import SwiftUI

/// Right-hand pane of the drawer: the markdown scratchpad.
struct ScratchpadView: View {
    @Environment(ScratchpadDocument.self) private var document

    var body: some View {
        MarkdownTextView(document: document)
            .overlay(alignment: .bottomTrailing) {
                if let error = document.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(8)
                }
            }
    }
}
