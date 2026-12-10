import Foundation

public enum Leader {
    /// Highest-scoring category. All zero (or empty) -> nil. On a tie for the top,
    /// `previous` wins if it is among the tied; otherwise the earliest in `Category.allCases`.
    public static func leader(points: [Category: Double], previous: Category?) -> Category? {
        let top = Category.allCases.map { points[$0] ?? 0 }.max() ?? 0
        guard top > 0 else { return nil }
        let tied = Category.allCases.filter { (points[$0] ?? 0) == top }
        if let previous, tied.contains(previous) { return previous }
        return tied.first
    }
}

public struct LandmarkAppearance: Equatable, Sendable {
    public var stage: Int
    public var base: Category?
    public var accents: [Category]

    public init(stage: Int, base: Category?, accents: [Category]) {
        self.stage = stage
        self.base = base
        self.accents = accents
    }
}

public enum Landmark {
    /// `base`: most frequent category in `history` (ties -> the most recently seen).
    /// `accents`: the other categories, in first-seen order, deduplicated.
    public static func appearance(stage: Int, history: [Category]) -> LandmarkAppearance {
        guard !history.isEmpty else { return LandmarkAppearance(stage: stage, base: nil, accents: []) }
        var counts: [Category: Int] = [:]
        var lastIndex: [Category: Int] = [:]
        var firstSeen: [Category] = []
        for (i, c) in history.enumerated() {
            counts[c, default: 0] += 1
            lastIndex[c] = i
            if !firstSeen.contains(c) { firstSeen.append(c) }
        }
        let base = firstSeen.max { a, b in
            counts[a]! != counts[b]! ? counts[a]! < counts[b]! : lastIndex[a]! < lastIndex[b]!
        }!
        return LandmarkAppearance(stage: stage, base: base, accents: firstSeen.filter { $0 != base })
    }
}
