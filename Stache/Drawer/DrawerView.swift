import SwiftUI

/// Drawer layout: clipboard history (~40%) on the left, scratchpad (~60%) on the right.
/// The material background and rounded corners come from the hosting `NSVisualEffectView`.
struct DrawerView: View {
    /// How much of the window background colour lies over the frosted material: the Opacity
    /// setting (decision 043). Without it, whatever is behind the drawer tints each part
    /// differently, so the same text looked lighter on one side than the other.
    @AppStorage(AppSettings.Key.drawerOpacity) private var opacity = AppSettings.defaultDrawerOpacity

    private var clampedOpacity: Double {
        let range = AppSettings.drawerOpacityRange
        return min(max(opacity, range.lowerBound), range.upperBound)
    }

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ClipListView()
                    .frame(width: proxy.size.width * 0.4)
                Divider()
                ScratchpadView()
            }
        }
        .background(
            UnevenRoundedRectangle(
                bottomLeadingRadius: DrawerController.cornerRadius,
                bottomTrailingRadius: DrawerController.cornerRadius
            )
            .fill(Color(nsColor: .windowBackgroundColor).opacity(clampedOpacity))
        )
    }
}
