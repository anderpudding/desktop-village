import Foundation

public struct DailyCounter: Codable, Equatable, Sendable {
    public var day: String
    public var count: Int

    public init(day: String = "", count: Int = 0) {
        self.day = day
        self.count = count
    }

    /// Increments the counter and returns the new value; any change of local day resets to 0 first.
    public mutating func next(at: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: at)
        let key = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        if key != day {
            day = key
            count = 0
        }
        // A damaged save can hold any number.
        count = max(0, count)
        if count < .max { count += 1 }
        return count
    }
}

public enum Scoring {
    /// A study stores how many files fell in each tier, not the weights themselves.
    public enum Tier: CaseIterable, Sendable {
        case full, reduced, minimal

        public var weight: Double {
            switch self {
            case .full: return 1.0
            case .reduced: return 0.3
            case .minimal: return 0.1
            }
        }
    }

    public static func tier(forNthFileOfDay n: Int) -> Tier {
        switch n {
        case ...30: return .full
        case 31...100: return .reduced
        default: return .minimal
        }
    }

    public static func weight(forNthFileOfDay n: Int) -> Double {
        tier(forNthFileOfDay: n).weight
    }
}

public enum Progression {
    public static let villageThresholds: [Double] = [0, 5, 60, 150, 300, 550, 900, 1800]
    public static let buildingThresholds: [Double] = [1, 10, 30, 70, 150, 300, 550, 900]
    private static let epsilon = 1e-9

    public static func villageLevel(totalPoints: Double) -> Int {
        max(1, villageThresholds.filter { totalPoints >= $0 - epsilon }.count)
    }

    public static func buildingLevel(points: Double) -> Int {
        buildingThresholds.filter { points >= $0 - epsilon }.count
    }

    public static func pointsToNextVillageLevel(totalPoints: Double) -> Double? {
        let level = villageLevel(totalPoints: totalPoints)
        guard level < villageThresholds.count else { return nil }
        return max(0, villageThresholds[level] - totalPoints)
    }

    public static func pointsToNextBuildingLevel(points: Double) -> Double? {
        let level = buildingLevel(points: points)
        guard level < buildingThresholds.count else { return nil }
        return max(0, buildingThresholds[level] - points)
    }
}
