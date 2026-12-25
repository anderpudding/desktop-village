import Foundation

extension Village {
    /// A made-up village of the given level (clamped to 1...8), for looking at the art and for tests. Never saved.
    /// Also in release builds, so the tests can run against them; the switches that show it are not.
    public static func demo(level: Int, leader: Category = .art) -> Village {
        let level = min(max(level, 1), Progression.villageThresholds.count)
        let order = [leader] + Category.allCases.filter { $0 != leader }
        let total = level == 1 ? 3 : Progression.villageThresholds[level - 1] * 1.05
        let shares = [0.5, 0.17, 0.12, 0.1, 0.07, 0.04]
        var points: [Category: Double] = [:]
        for (c, share) in zip(order, shares) { points[c] = total * share }

        // Mostly the leader, with one earlier favourite or two leaving their mark.
        let history = (1..<level).map { step -> Category in
            switch step {
            case 3: return order[2]
            case 5: return order[4]
            default: return leader
            }
        }
        let relics = RelicCatalog.all.map(\.id)
        return Village(
            id: UUID(uuid: (0xDE, 0x30, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, UInt8(level))),
            region: .meadow, points: points, landmarkHistory: Array(history), leader: leader,
            placedRelics: Array(relics.prefix(level * 5 / 2)))
    }
}
