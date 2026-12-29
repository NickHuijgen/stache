import SwiftUI

/// A cheat sheet of the markdown the notes editor styles (decision 049). Shown as a card over the
/// note, not a popover: a popover is a separate window, and the drawer closes when it loses focus.
/// Toggled with the ? button next to the title or ⌘/; Esc closes it before the drawer.
struct MarkdownHelp: View {
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Markdown").font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
            }
            // Scrolls only when the drawer is too short for the whole list.
            ViewThatFits(in: .vertical) {
                list
                ScrollView { list }
            }
        }
        .padding(12)
        .frame(width: 330)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 2) {
                ForEach(Self.hints) { hint in
                    GridRow {
                        Text(hint.syntax)
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        hint.example
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Self.tips, id: \.self) { tip in
                    Text(tip).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Content

    struct Hint: Identifiable {
        /// What to type. Also the line the tests style, to check the editor really supports it.
        let syntax: String
        /// The style `MarkdownStyler` must produce for `syntax` (nil: checked by hand in the tests).
        let style: MarkdownStyler.Style?
        let fence: MarkdownStyler.FenceKind
        let example: AnyView
        var id: String { syntax }

        init(_ syntax: String, _ style: MarkdownStyler.Style?, fence: MarkdownStyler.FenceKind = .none,
             @ViewBuilder example: () -> some View) {
            self.syntax = syntax
            self.style = style
            self.fence = fence
            self.example = AnyView(example())
        }
    }

    /// The common form of everything the editor styles (MarkdownStyler's "Supported" list), in the
    /// order people reach for it. The alternatives (`__bold__`, `_italic_`, `*` and `+` lists) are
    /// named in the tips rather than given rows, to keep the card short.
    static let hints: [Hint] = [
        Hint("# Heading", .heading(level: 1)) { Text("Heading").font(.title3.bold()) },
        Hint("## Heading", .heading(level: 2)) { Text("Heading").font(.headline) },
        Hint("### Heading", .heading(level: 3)) { Text("Heading").font(.subheadline.bold()) },
        Hint("**bold**", .bold) { Text("bold").bold() },
        Hint("*italic*", .italic) { Text("italic").italic() },
        Hint("~~strike~~", .strikethrough) { Text("strike").strikethrough() },
        Hint("`code`", .inlineCode) {
            Text("code").font(.system(.callout, design: .monospaced))
                .padding(.horizontal, 3).background(.quaternary, in: RoundedRectangle(cornerRadius: 3))
        },
        Hint("```", .codeBlock, fence: .open) {
            Text("fences a code block").foregroundStyle(.secondary)
        },
        Hint("- item", .listMarker) { Text("•  item") },
        Hint("1. item", .listMarker) { Text("1.  item") },
        Hint("- [ ] to do", .checkbox(checked: false)) { Label("to do", systemImage: "square") },
        Hint("- [x] done", .checkbox(checked: true)) {
            Label { Text("done").strikethrough().foregroundStyle(.secondary) } icon: { Image(systemName: "checkmark.square") }
        },
        Hint("> quote", .quote) {
            HStack(spacing: 6) {
                Rectangle().fill(.tertiary).frame(width: 2, height: 14)
                Text("quote").italic().foregroundStyle(.secondary)
            }
        },
        Hint("[text](https://…)", .link(url: "https://…")) { Text("text").foregroundStyle(.link).underline() },
        Hint("\\*not italic\\*", nil) { Text(verbatim: "*not italic*") },
    ]

    static let tips = [
        "__bold__, _italic_ and * or + list markers work too.",
        "Return continues a list; Return on an empty item ends it.",
        "Tab indents a list item. ⇧Tab outdents any line.",
        "Click a checkbox to tick it. ⌘-click a link to open it.",
    ]
}
