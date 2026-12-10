import SwiftUI

/// Placeholder layout: clipboard history (~40%) on the left, scratchpad (~60%) on the right.
/// The material background and rounded corners come from the hosting `NSVisualEffectView`.
struct DrawerView: View {
    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                placeholder("Clipboard", systemImage: "doc.on.clipboard")
                    .frame(width: proxy.size.width * 0.4)
                Divider()
                placeholder("Scratchpad", systemImage: "square.and.pencil")
            }
        }
    }

    private func placeholder(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
