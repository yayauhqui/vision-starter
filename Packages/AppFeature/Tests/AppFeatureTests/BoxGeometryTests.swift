@testable import AppFeature
import CoreGraphics
import Testing

struct BoxGeometryTests {
    @Test func fullImageSameAspectFillsView() {
        let rect = BoxGeometry.viewRect(
            for: CGRect(x: 0, y: 0, width: 1, height: 1),
            imageSize: CGSize(width: 720, height: 1280),
            viewSize: CGSize(width: 360, height: 640),
            contentMode: .fill
        )
        #expect(rect == CGRect(x: 0, y: 0, width: 360, height: 640))
    }

    @Test func flipsVisionOriginFromBottomToTop() {
        // Top-right quadrant in Vision coordinates (origin bottom-left)…
        let rect = BoxGeometry.viewRect(
            for: CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            imageSize: CGSize(width: 720, height: 1280),
            viewSize: CGSize(width: 360, height: 640),
            contentMode: .fill
        )
        // …is the top-right quadrant on screen (origin top-left).
        #expect(rect == CGRect(x: 180, y: 0, width: 180, height: 320))
    }

    @Test func aspectFillCropsTheSides() {
        let rect = BoxGeometry.viewRect(
            for: CGRect(x: 0, y: 0, width: 1, height: 1),
            imageSize: CGSize(width: 100, height: 100),
            viewSize: CGSize(width: 200, height: 400),
            contentMode: .fill
        )
        #expect(rect == CGRect(x: -100, y: 0, width: 400, height: 400))
    }

    @Test func aspectFitLetterboxes() {
        let rect = BoxGeometry.viewRect(
            for: CGRect(x: 0, y: 0, width: 1, height: 1),
            imageSize: CGSize(width: 100, height: 100),
            viewSize: CGSize(width: 200, height: 400),
            contentMode: .fit
        )
        #expect(rect == CGRect(x: 0, y: 100, width: 200, height: 200))
    }

    @Test func emptyImageSizeGivesZeroRect() {
        let rect = BoxGeometry.viewRect(
            for: CGRect(x: 0, y: 0, width: 1, height: 1),
            imageSize: .zero,
            viewSize: CGSize(width: 200, height: 400),
            contentMode: .fill
        )
        #expect(rect == .zero)
    }
}

struct SaliencyBoxSelectionTests {
    @Test func keepsLargestBoxesAboveMinimumArea() {
        let small = CGRect(x: 0, y: 0, width: 0.05, height: 0.05) // area 0.0025
        let medium = CGRect(x: 0, y: 0, width: 0.3, height: 0.3) // 0.09
        let large = CGRect(x: 0, y: 0, width: 0.6, height: 0.6) // 0.36
        let tiny = CGRect(x: 0, y: 0, width: 0.2, height: 0.2) // 0.04

        let boxes = SaliencyObjectDetector.largestBoxes(
            [small, medium, large, tiny], limit: 2, minimumArea: 0.01
        )
        #expect(boxes == [large, medium])
    }

    @Test func nonPositiveLimitIsEmpty() {
        let boxes = SaliencyObjectDetector.largestBoxes(
            [CGRect(x: 0, y: 0, width: 1, height: 1)], limit: 0, minimumArea: 0
        )
        #expect(boxes.isEmpty)
    }
}
