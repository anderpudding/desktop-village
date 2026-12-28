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
    /// Far beyond real use: a number past these comes from a damaged save and can crash or never end.
    public static let maxFiles = 1_000_000   // of each tier
    public static let maxFixedDuration: TimeInterval = 86_400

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

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func count(_ key: CodingKeys) throws -> Int {
            let n = try c.decode(Int.self, forKey: key)
            guard (0...Self.maxFiles).contains(n) else {
                throw DecodingError.dataCorruptedError(forKey: key, in: c, debugDescription: "count out of range")
            }
            return n
        }
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        full = try count(.full)
        reduced = try count(.reduced)
        minimal = try count(.minimal)
        fixedDuration = try c.decodeIfPresent(TimeInterval.self, forKey: .fixedDuration)
        if let seconds = fixedDuration, !(0...Self.maxFixedDuration).contains(seconds) {
            throw DecodingError.dataCorruptedError(forKey: .fixedDuration, in: c,
                                                   debugDescription: "duration out of range")
        }
        relics = try c.decode([String].self, forKey: .relics)
    }

    public mutating func add(_ tier: Scoring.Tier) {
        // Never more than can be read back.
        switch tier {
        case .full: if full < Self.maxFiles { full += 1 }
        case .reduced: if reduced < Self.maxFiles { reduced += 1 }
        case .minimal: if minimal < Self.maxFiles { minimal += 1 }
        }
    }

    // The counts can be set to anything in memory, and repeating a weight that often would crash.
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
