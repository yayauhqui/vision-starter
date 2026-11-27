import CoreGraphics
import CoreML
import CoreVideo
import ImageIO
import Vision

public protocol ImageClassifying: Sendable {
    func classify(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) throws -> [Classification]
    func classify(cgImage: CGImage, orientation: CGImagePropertyOrientation) throws -> [Classification]
}

/// Classifies images with Apple's built-in Vision classifier (no model file needed).
///
/// To use your own Core ML model, add the compiled model to the package and
/// replace `VNClassifyImageRequest` with `VNCoreMLRequest(model:)`.
public struct VisionImageClassifier: ImageClassifying {
    public var limit: Int
    public var minimumConfidence: Float

    public init(limit: Int = 5, minimumConfidence: Float = 0.1) {
        self.limit = limit
        self.minimumConfidence = minimumConfidence
    }

    public func classify(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) throws -> [Classification] {
        try perform(VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation))
    }

    public func classify(
        cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> [Classification] {
        try perform(VNImageRequestHandler(cgImage: cgImage, orientation: orientation))
    }

    private func perform(_ handler: VNImageRequestHandler) throws -> [Classification] {
        let request = VNClassifyImageRequest()
        #if targetEnvironment(simulator)
            // The simulator has no Neural Engine; force CPU inference.
            if let cpu = MLComputeDevice.allComputeDevices.first(where: Self.isCPU) {
                request.setComputeDevice(cpu, for: .main)
            }
        #endif
        try handler.perform([request])
        let items = (request.results ?? []).map {
            Classification(identifier: $0.identifier, confidence: $0.confidence)
        }
        return ClassificationRanking.top(items, limit: limit, minimumConfidence: minimumConfidence)
    }

    private static func isCPU(_ device: MLComputeDevice) -> Bool {
        if case .cpu = device { return true }
        return false
    }
}
