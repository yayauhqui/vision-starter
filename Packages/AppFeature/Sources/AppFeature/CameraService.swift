import AVFoundation
import os

/// Owns the capture session and delivers video frames on a background queue.
public final class CameraService: NSObject, @unchecked Sendable {
    public let session = AVCaptureSession()

    /// Called on a background queue for every frame. Set it before calling `start()`.
    public var onFrame: ((CVPixelBuffer) -> Void)?

    private let sessionQueue = DispatchQueue(label: "CameraService.session")
    private let videoQueue = DispatchQueue(label: "CameraService.video", qos: .userInitiated)
    private let output = AVCaptureVideoDataOutput()
    private var isConfigured = false
    private var observers: [NSObjectProtocol] = []

    // Diagnostics (touched only on videoQueue)
    private let log = Logger(subsystem: "VisionStarter", category: "Camera")
    private var framesSinceReport = 0
    private var droppedSinceReport = 0
    private var lastReport = ProcessInfo.processInfo.systemUptime

    override public init() {
        super.init()
        observeSession()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            true
        case .notDetermined:
            await AVCaptureDevice.requestAccess(for: .video)
        default:
            false
        }
    }

    public func start() {
        sessionQueue.async { [self] in
            if !isConfigured { configure() }
            if isConfigured, !session.isRunning {
                session.startRunning()
                log.info("startRunning() returned, isRunning=\(self.session.isRunning)")
            }
        }
    }

    public func stop() {
        sessionQueue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .hd1280x720
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            log.error("No back wide-angle camera found")
            return
        }
        let input: AVCaptureDeviceInput
        do {
            input = try AVCaptureDeviceInput(device: device)
        } catch {
            log.error("Could not create camera input: \(error.localizedDescription, privacy: .public)")
            return
        }
        guard session.canAddInput(input) else {
            log.error("Session cannot add camera input")
            return
        }
        session.addInput(input)

        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(output) else {
            log.error("Session cannot add video output")
            return
        }
        session.addOutput(output)

        isConfigured = true
        let preset = session.sessionPreset.rawValue
        log.info("Configured camera '\(device.localizedName, privacy: .public)' preset=\(preset, privacy: .public)")
    }

    private func observeSession() {
        let center = NotificationCenter.default
        let log = self.log
        observers = [
            center.addObserver(forName: AVCaptureSession.didStartRunningNotification, object: session, queue: nil) { _ in
                log.info("Session started running")
            },
            center.addObserver(forName: AVCaptureSession.didStopRunningNotification, object: session, queue: nil) { _ in
                log.info("Session stopped running")
            },
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { note in
                let reason = note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int ?? -1
                log.error("Session interrupted, reason=\(reason)")
            },
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { _ in
                log.info("Session interruption ended")
            },
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { note in
                let error = note.userInfo?[AVCaptureSessionErrorKey] as? Error
                log.error("Session runtime error: \(error?.localizedDescription ?? "unknown", privacy: .public)")
            },
        ]
    }

    /// Average brightness 0–255 of a BGRA frame, sampled on a 32×32 grid.
    static func averageBrightness(of buffer: CVPixelBuffer) -> Int {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return -1 }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        var sum = 0
        var count = 0
        for row in stride(from: 0, to: height, by: max(height / 32, 1)) {
            for column in stride(from: 0, to: width, by: max(width / 32, 1)) {
                let index = row * bytesPerRow + column * 4
                sum += (Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2])) / 3
                count += 1
            }
        }
        return count > 0 ? sum / count : -1
    }

    private func reportIfNeeded(_ buffer: CVPixelBuffer) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastReport >= 2 else { return }
        let fps = Double(framesSinceReport) / (now - lastReport)
        let brightness = Self.averageBrightness(of: buffer)
        let dropped = droppedSinceReport
        log.info("frames: \(fps, format: .fixed(precision: 1)) fps, dropped: \(dropped), brightness: \(brightness)/255")
        framesSinceReport = 0
        droppedSinceReport = 0
        lastReport = now
    }
}

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    public func captureOutput(
        _: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from _: AVCaptureConnection
    ) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        framesSinceReport += 1
        reportIfNeeded(buffer)
        onFrame?(buffer)
    }

    public func captureOutput(
        _: AVCaptureOutput,
        didDrop _: CMSampleBuffer,
        from _: AVCaptureConnection
    ) {
        droppedSinceReport += 1
    }
}
