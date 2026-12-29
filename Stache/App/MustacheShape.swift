import CoreGraphics

/// Stache's mark: a mustache silhouette, used for the menu bar icon and the app icon
/// (decision 053). Drawn from Béziers, so it is sharp at every size and needs no image files.
enum MustacheShape {
    /// Width / height of the shape's bounding box.
    static let aspectRatio: CGFloat = 2 / 0.5

    /// The mustache filling `rect` (keeping its aspect ratio, centred), in a y-up coordinate space.
    static func path(in rect: CGRect) -> CGPath {
        let height = min(rect.height, rect.width / aspectRatio)
        let width = height * aspectRatio
        let origin = CGPoint(x: rect.midX - width / 2, y: rect.midY - height / 2)
        // Right half in units: x 0 (centre) … 1 (tip), y 0 … 0.5. The left half mirrors it.
        func point(_ x: CGFloat, _ y: CGFloat, mirrored: Bool) -> CGPoint {
            let ux = mirrored ? 1 - x : 1 + x
            return CGPoint(x: origin.x + ux * width / 2, y: origin.y + y * height / 0.5)
        }
        let segments: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.10, 0.44, 0.28, 0.50, 0.42, 0.48), // top of the lobe
            (0.58, 0.46, 0.68, 0.26, 0.80, 0.22), // down towards the tip
            (0.90, 0.19, 0.98, 0.30, 1.00, 0.42), // tip curls up
            (1.02, 0.18, 0.92, 0.04, 0.76, 0.07), // back under the curl
            (0.60, 0.10, 0.50, 0.01, 0.34, 0.04), // bottom of the lobe
            (0.20, 0.07, 0.08, 0.17, 0.00, 0.17), // to the centre
        ]
        let path = CGMutablePath()
        path.move(to: point(0, 0.30, mirrored: false))
        for s in segments {
            path.addCurve(to: point(s.4, s.5, mirrored: false),
                          control1: point(s.0, s.1, mirrored: false), control2: point(s.2, s.3, mirrored: false))
        }
        // Left half: the same curves backwards, mirrored, from the centre bottom back to the top.
        let ends: [(CGFloat, CGFloat)] = [(0, 0.30)] + segments.map { ($0.4, $0.5) }
        for (index, s) in segments.enumerated().reversed() {
            let end = ends[index]
            path.addCurve(to: point(end.0, end.1, mirrored: true),
                          control1: point(s.2, s.3, mirrored: true), control2: point(s.0, s.1, mirrored: true))
        }
        path.closeSubpath()
        return path
    }
}
