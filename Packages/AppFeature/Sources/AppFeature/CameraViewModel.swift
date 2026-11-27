import ImageIO
import Observation
import UIKit

@MainActor
@Observable
public final class CameraViewModel {
    public enum Status: Equatable {
        case idle
        case running
        case denied
        case unavailable
    }

    public private(set) var status: Status = .idle
    public private(set) var results: [Classification] = []
    public private(set) var selectedImage: UIImage?
    public private(set) var errorMessage: String?

    public let camera: CameraService
    private let classifier: any ImageClassifying
    private let throttle = FrameThrottle(interval: 0.25)

    public init(
        camera: CameraService = CameraService(),
        classifier: any ImageClassifying = VisionImageClassifier()
    ) {
        self.camera = camera
        self.classifier = classifier
    }

    public func start() async {
        guard status != .running, selectedImage == nil else { return }
        #if targetEnvironment(simulator)
            status = .unavailable // no camera in the simulator: use "Pick photo"
        #else
            guard await CameraService.requestAccess() else {
                status = .denied
                return
            }
            let classifier = classifier
            let throttle = throttle
            camera.onFrame = { [weak self] buffer in
                guard throttle.shouldProcess() else { return }
                // Back camera buffers are landscape; the app is portrait-only.
                let items = (try? classifier.classify(pixelBuffer: buffer, orientation: .right)) ?? []
                Task { @MainActor in self?.results = items }
            }
            camera.start()
            status = .running
        #endif
    }

    public func stop() {
        camera.stop()
        if status == .running { status = .idle }
    }

    public func classify(image: UIImage) async {
        stop()
        selectedImage = image
        guard let cgImage = image.cgImage else {
            results = []
            return
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let classifier = classifier
        do {
            results = try await Task.detached(priority: .userInitiated) {
                try classifier.classify(cgImage: cgImage, orientation: orientation)
            }.value
            errorMessage = nil
        } catch {
            results = []
            errorMessage = error.localizedDescription
        }
    }

    public func clearPhoto() async {
        selectedImage = nil
        results = []
        errorMessage = nil
        await start()
    }
}
