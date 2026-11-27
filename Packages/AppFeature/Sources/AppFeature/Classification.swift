import Foundation

/// A single label produced by an image classifier.
public struct Classification: Identifiable, Equatable, Sendable {
    public let identifier: String
    public let confidence: Float

    public var id: String { identifier }

    public init(identifier: String, confidence: Float) {
        self.identifier = identifier
        self.confidence = confidence
    }

    /// Human-readable label, e.g. `golden_retriever` → `Golden retriever`.
    public var label: String {
        let spaced = identifier.replacingOccurrences(of: "_", with: " ")
        guard let first = spaced.first else { return spaced }
        return first.uppercased() + spaced.dropFirst()
    }
}

public enum ClassificationRanking {
    /// Keeps the `limit` most confident results at or above `minimumConfidence`.
    public static func top(
        _ items: [Classification],
        limit: Int,
        minimumConfidence: Float
    ) -> [Classification] {
        guard limit > 0 else { return [] }
        return Array(
            items
                .filter { $0.confidence >= minimumConfidence }
                .sorted { $0.confidence > $1.confidence }
                .prefix(limit)
        )
    }
}
