import Foundation

/// Lets at most one frame through per `interval`. Classifying every frame
/// wastes battery; a few results per second is plenty for a live overlay.
final class FrameThrottle: @unchecked Sendable {
    private let interval: TimeInterval
    private var lastProcessed: TimeInterval = -.infinity
    private let lock = NSLock()

    init(interval: TimeInterval) {
        self.interval = interval
    }

    func shouldProcess(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard now - lastProcessed >= interval else { return false }
        lastProcessed = now
        return true
    }
}
