import SwiftUI

/// Placeholder layout: clipboard history (~40%) on the left, scratchpad (~60%) on the right.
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
        .background(.regularMaterial)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14))
    }

    private func placeholder(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
