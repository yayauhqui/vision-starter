@testable import AppFeature
import Testing

struct ClassificationTests {
    @Test func labelIsHumanReadable() {
        #expect(Classification(identifier: "golden_retriever", confidence: 0.9).label == "Golden retriever")
        #expect(Classification(identifier: "", confidence: 0.9).label == "")
    }

    @Test func rankingFiltersSortsAndLimits() {
        let items = [
            Classification(identifier: "cat", confidence: 0.2),
            Classification(identifier: "dog", confidence: 0.9),
            Classification(identifier: "car", confidence: 0.05),
            Classification(identifier: "tree", confidence: 0.5),
        ]
        let top = ClassificationRanking.top(items, limit: 2, minimumConfidence: 0.1)
        #expect(top.map(\.identifier) == ["dog", "tree"])
    }

    @Test func rankingWithNonPositiveLimitIsEmpty() {
        let items = [Classification(identifier: "dog", confidence: 0.9)]
        #expect(ClassificationRanking.top(items, limit: 0, minimumConfidence: 0).isEmpty)
    }
}

struct FrameThrottleTests {
    @Test func dropsFramesInsideInterval() {
        let throttle = FrameThrottle(interval: 0.25)
        #expect(throttle.shouldProcess(now: 0))
        #expect(!throttle.shouldProcess(now: 0.1))
        #expect(throttle.shouldProcess(now: 0.3))
    }
}
