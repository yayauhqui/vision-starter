import CoreGraphics
import CoreML
import CoreVideo
import ImageIO
import Vision

/// A region of the image plus the label the classifier gave it.
public struct DetectedObject: Identifiable, Equatable, Sendable {
    public let id: Int
    /// Normalized Vision coordinates (0–1, origin bottom-left) in the upright image.
    public let boundingBox: CGRect
    public let classification: Classification?

    public init(id: Int, boundingBox: CGRect, classification: Classification?) {
        self.id = id
        self.boundingBox = boundingBox
        self.classification = classification
    }

    public var title: String { classification?.label ?? "Object" }
}

public protocol ObjectDetecting: Sendable {
    func detect(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) throws -> [DetectedObject]
    func detect(cgImage: CGImage, orientation: CGImagePropertyOrientation) throws -> [DetectedObject]
}

/// Finds regions that "stand out" with Vision's objectness saliency (class-agnostic),
/// then labels each region with Apple's built-in classifier, restricted to that box.
/// No model file needed.
///
/// For named classes and tighter boxes, replace this with a Core ML object detector:
/// `VNCoreMLRequest` returns `VNRecognizedObjectObservation`s (box + labels) directly.
public struct SaliencyObjectDetector: ObjectDetecting {
    public var maxObjects: Int
    public var minimumArea: CGFloat
    public var minimumConfidence: Float

    public init(maxObjects: Int = 3, minimumArea: CGFloat = 0.01, minimumConfidence: Float = 0.1) {
        self.maxObjects = maxObjects
        self.minimumArea = minimumArea
        self.minimumConfidence = minimumConfidence
    }

    public func detect(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) throws -> [DetectedObject] {
        try detect(with: VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation))
    }

    public func detect(
        cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> [DetectedObject] {
        try detect(with: VNImageRequestHandler(cgImage: cgImage, orientation: orientation))
    }

    private func detect(with handler: VNImageRequestHandler) throws -> [DetectedObject] {
        let saliency = VNGenerateObjectnessBasedSaliencyImageRequest()
        Self.preferCPUOnSimulator(saliency)
        try handler.perform([saliency])

        let regions = (saliency.results?.first?.salientObjects ?? []).map(\.boundingBox)
        let boxes = Self.largestBoxes(regions, limit: maxObjects, minimumArea: minimumArea)

        var objects: [DetectedObject] = []
        for (index, box) in boxes.enumerated() {
            let request = VNClassifyImageRequest()
            request.regionOfInterest = box // classify only what's inside the box
            Self.preferCPUOnSimulator(request)
            try handler.perform([request])
            let items = (request.results ?? []).map {
                Classification(identifier: $0.identifier, confidence: $0.confidence)
            }
            let best = ClassificationRanking.top(items, limit: 1, minimumConfidence: minimumConfidence).first
            objects.append(DetectedObject(id: index, boundingBox: box, classification: best))
        }
        return objects
    }

    /// Keeps the `limit` largest boxes whose area (as a fraction of the image) is at least `minimumArea`.
    static func largestBoxes(_ boxes: [CGRect], limit: Int, minimumArea: CGFloat) -> [CGRect] {
        guard limit > 0 else { return [] }
        return Array(
            boxes
                .filter { $0.width * $0.height >= minimumArea }
                .sorted { $0.width * $0.height > $1.width * $1.height }
                .prefix(limit)
        )
    }

    private static func preferCPUOnSimulator(_ request: VNRequest) {
        #if targetEnvironment(simulator)
            // The simulator has no Neural Engine; force CPU inference.
            if let cpu = MLComputeDevice.allComputeDevices.first(where: isCPU) {
                request.setComputeDevice(cpu, for: .main)
            }
        #endif
    }

    private static func isCPU(_ device: MLComputeDevice) -> Bool {
        if case .cpu = device { return true }
        return false
    }
}
