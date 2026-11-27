import CoreGraphics
import CoreVideo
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
    public private(set) var objects: [DetectedObject] = []
    /// Upright size of the image the boxes refer to (needed to map them onto the screen).
    public private(set) var imageSize: CGSize = .zero
    public private(set) var selectedImage: UIImage?
    public private(set) var errorMessage: String?

    public let camera: CameraService
    private let detector: any ObjectDetecting
    private let throttle = FrameThrottle(interval: 0.25)

    public init(
        camera: CameraService = CameraService(),
        detector: any ObjectDetecting = SaliencyObjectDetector()
    ) {
        self.camera = camera
        self.detector = detector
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
            let detector = detector
            let throttle = throttle
            camera.onFrame = { [weak self] buffer in
                guard throttle.shouldProcess() else { return }
                // Back camera buffers are landscape; `.right` makes them upright for the
                // portrait UI, so the upright size is the buffer's size with sides swapped.
                let size = CGSize(width: CVPixelBufferGetHeight(buffer), height: CVPixelBufferGetWidth(buffer))
                let found = (try? detector.detect(pixelBuffer: buffer, orientation: .right)) ?? []
                Task { @MainActor in
                    self?.imageSize = size
                    self?.objects = found
                }
            }
            camera.start()
            status = .running
        #endif
    }

    public func stop() {
        camera.stop()
        if status == .running { status = .idle }
    }

    public func analyze(image: UIImage) async {
        stop()
        selectedImage = image
        imageSize = image.size // already accounts for EXIF orientation
        guard let cgImage = image.cgImage else {
            objects = []
            return
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let detector = detector
        do {
            objects = try await Task.detached(priority: .userInitiated) {
                try detector.detect(cgImage: cgImage, orientation: orientation)
            }.value
            errorMessage = nil
        } catch {
            objects = []
            errorMessage = error.localizedDescription
        }
    }

    public func clearPhoto() async {
        selectedImage = nil
        objects = []
        errorMessage = nil
        await start()
    }
}
