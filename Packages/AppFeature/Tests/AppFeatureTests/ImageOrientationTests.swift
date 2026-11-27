@testable import AppFeature
import ImageIO
import Testing
import UIKit

struct ImageOrientationTests {
    @Test(arguments: [
        (UIImage.Orientation.up, CGImagePropertyOrientation.up),
        (.right, .right),
        (.leftMirrored, .leftMirrored),
    ])
    func mapsUIKitOrientation(input: UIImage.Orientation, expected: CGImagePropertyOrientation) {
        #expect(CGImagePropertyOrientation(input) == expected)
    }
}
