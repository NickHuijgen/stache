import SwiftUI

/// Drawer layout: clipboard history (~40%) on the left, scratchpad (~60%) on the right.
/// The material background and rounded corners come from the hosting `NSVisualEffectView`.
struct DrawerView: View {
    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ClipListView()
                    .frame(width: proxy.size.width * 0.4)
                Divider()
                ScratchpadView()
            }
        }
    }
}
