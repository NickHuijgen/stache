import CoreGraphics
import Testing
@testable import Stache

/// Thumbnail sizing rules (decision 035).
struct ThumbnailLayoutTests {
    @Test func wideImageIsLimitedByTheBoxWidth() {
        // The 3316×176 strip that used to stretch across the whole row.
        let size = ThumbnailLayout.fittedSize(pixelSize: CGSize(width: 3316, height: 176), in: ThumbnailLayout.rowBox)
        #expect(abs(size.width - 240) < 0.001)
        #expect(abs(size.height - 240 * 176 / 3316) < 0.001)
    }

    @Test func tallImageIsLimitedByTheBoxHeight() {
        let size = ThumbnailLayout.fittedSize(pixelSize: CGSize(width: 1000, height: 2000), in: ThumbnailLayout.rowBox)
        #expect(size == CGSize(width: 28, height: 56))
    }

    @Test func smallImageIsNotEnlarged() {
        let size = ThumbnailLayout.fittedSize(pixelSize: CGSize(width: 20, height: 10), in: ThumbnailLayout.rowBox)
        #expect(size == CGSize(width: 20, height: 10))
    }

    @Test func expandedBoxIsOnlyLimitedInHeight() {
        let size = ThumbnailLayout.fittedSize(pixelSize: CGSize(width: 3316, height: 176), in: ThumbnailLayout.expandedBox)
        #expect(size == CGSize(width: 3316, height: 176))
    }

    @Test func zeroSizeIsSafe() {
        #expect(ThumbnailLayout.fittedSize(pixelSize: .zero, in: ThumbnailLayout.rowBox) == .zero)
    }

    @Test func decodeSizeUsesTheLongestDisplayedSide() {
        // 240×13 pt on a 2× screen: the width decides, not the height (the old bug decoded 179 px).
        let pixels = ThumbnailLayout.decodePixelSize(
            displayed: CGSize(width: 240, height: 13), displayScale: 2, pixelSize: CGSize(width: 3316, height: 176)
        )
        #expect(pixels == 480)
    }

    @Test func decodeSizeRoundsUpToCacheFriendlySteps() {
        let pixels = ThumbnailLayout.decodePixelSize(displayed: CGSize(width: 100.4, height: 50), displayScale: 2, pixelSize: nil)
        #expect(pixels == 224)
    }

    @Test func decodeSizeNeverExceedsFullResolution() {
        let pixels = ThumbnailLayout.decodePixelSize(
            displayed: CGSize(width: 1200, height: 64), displayScale: 2, pixelSize: CGSize(width: 2000, height: 106)
        )
        #expect(pixels == 2000)
    }
}
