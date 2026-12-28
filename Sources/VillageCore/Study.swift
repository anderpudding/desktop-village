import Foundation

public enum ResearchTime {
    /// The very first tidy-up, so a new player sees a result right away.
    public static let firstTidy: TimeInterval = 60

    public static func duration(files: Int) -> TimeInterval {
        Double(min(120, 10 + 4 * (max(1, files) - 1))) * 60
    }
}

/// Research under way. Only counts and relic ids are kept: nothing about the deleted files.
public struct Study: Codable, Equatable, Sendable {
    public var startedAt: Date
    public var full: Int
    public var reduced: Int
    public var minimal: Int
    /// Set for the first tidy-up and by the development switch.
    public var fixedDuration: TimeInterval?
    public var relics: [String]

    public init(startedAt: Date, fixedDuration: TimeInterval? = nil) {
        self.startedAt = startedAt
        self.full = 0
        self.reduced = 0
        self.minimal = 0
        self.fixedDuration = fixedDuration
        self.relics = []
    }

    public mutating func add(_ tier: Scoring.Tier) {
        switch tier {
        case .full: full += 1
        case .reduced: reduced += 1
        case .minimal: minimal += 1
        }
    }

    // A damaged save can hold negative counts, and repeating a weight that often would crash.
    public var fileCount: Int { max(0, full) + max(0, reduced) + max(0, minimal) }

    /// Largest first: the order in which files were dropped is not saved.
    public var weights: [Double] {
        Array(repeating: Scoring.Tier.full.weight, count: max(0, full))
            + Array(repeating: Scoring.Tier.reduced.weight, count: max(0, reduced))
            + Array(repeating: Scoring.Tier.minimal.weight, count: max(0, minimal))
    }

    public var duration: TimeInterval { fixedDuration ?? ResearchTime.duration(files: fileCount) }
    public var endsAt: Date { startedAt.addingTimeInterval(duration) }
}
