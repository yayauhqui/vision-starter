import CoreGraphics

public enum BoxGeometry {
    public enum ContentMode: Sendable {
        /// Image fills the view and is cropped (camera preview: `resizeAspectFill`).
        case fill
        /// Image fits inside the view with letterboxing (photo: `scaledToFit`).
        case fit
    }

    /// Converts a normalized Vision rect (origin bottom-left) in an upright image of `imageSize`
    /// into view coordinates (origin top-left) for that image drawn in `viewSize` with `contentMode`.
    public static func viewRect(
        for normalized: CGRect,
        imageSize: CGSize,
        viewSize: CGSize,
        contentMode: ContentMode
    ) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let widthScale = viewSize.width / imageSize.width
        let heightScale = viewSize.height / imageSize.height
        let scale = contentMode == .fill ? max(widthScale, heightScale) : min(widthScale, heightScale)

        let drawnWidth = imageSize.width * scale
        let drawnHeight = imageSize.height * scale
        let originX = (viewSize.width - drawnWidth) / 2
        let originY = (viewSize.height - drawnHeight) / 2

        return CGRect(
            x: originX + normalized.minX * drawnWidth,
            y: originY + (1 - normalized.maxY) * drawnHeight,
            width: normalized.width * drawnWidth,
            height: normalized.height * drawnHeight
        )
    }
}
