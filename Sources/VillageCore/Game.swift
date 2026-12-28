import Foundation

// Encode `[Category: Double]` as a JSON object keyed by name instead of an alternating array.
extension Category: CodingKeyRepresentable {
    public var codingKey: any CodingKey { _CategoryKey(stringValue: rawValue) }

    public init?<T: CodingKey>(codingKey: T) {
        self.init(rawValue: codingKey.stringValue)
    }
}

private struct _CategoryKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

public enum RegionID: String, Codable, CaseIterable, Sendable {
    case meadow, snowpeak, desert, seaside
}

public enum RegionCatalog {
    public static let shipped: [RegionID] = [.meadow]
}

public struct Village: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var region: RegionID
    public var points: [Category: Double]
    public var landmarkHistory: [Category]
    public var leader: Category?
    public var placedRelics: [String]
    public var studies: [Category: Study]

    public init(id: UUID = UUID(), region: RegionID, points: [Category: Double] = [:],
                landmarkHistory: [Category] = [], leader: Category? = nil, placedRelics: [String] = [],
                studies: [Category: Study] = [:]) {
        self.id = id
        self.region = region
        self.points = points
        self.landmarkHistory = landmarkHistory
        self.leader = leader
        self.placedRelics = placedRelics
        self.studies = studies
    }

    private enum CodingKeys: String, CodingKey {
        case id, region, points, landmarkHistory, leader, placedRelics, studies
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        region = try c.decodeIfPresent(RegionID.self, forKey: .region) ?? .meadow
        points = try c.decodeIfPresent([Category: Double].self, forKey: .points) ?? [:]
        landmarkHistory = try c.decodeIfPresent([Category].self, forKey: .landmarkHistory) ?? []
        leader = try c.decodeIfPresent(Category.self, forKey: .leader)
        placedRelics = try c.decodeIfPresent([String].self, forKey: .placedRelics) ?? []
        // Losing research under way is better than losing the village with it.
        studies = (try? c.decodeIfPresent([Category: Study].self, forKey: .studies)) ?? [:]
    }

    public var totalPoints: Double { points.values.reduce(0, +) }
    public var level: Int { Progression.villageLevel(totalPoints: totalPoints) }

    public func buildingLevel(_ c: Category) -> Int {
        Progression.buildingLevel(points: points[c] ?? 0)
    }
}

public struct GameState: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var villages: [Village]
    public var activeVillageID: UUID
    public var daily: DailyCounter
    public var foundRelics: Set<String>
    public var expeditionWaiting: Bool

    public init(schemaVersion: Int = SaveStore.currentSchemaVersion, villages: [Village], activeVillageID: UUID,
                daily: DailyCounter = DailyCounter(), foundRelics: Set<String> = [],
                expeditionWaiting: Bool = false) {
        self.schemaVersion = schemaVersion
        self.villages = villages
        self.activeVillageID = activeVillageID
        self.daily = daily
        self.foundRelics = foundRelics
        self.expeditionWaiting = expeditionWaiting
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, villages, activeVillageID, daily, foundRelics, expeditionWaiting
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        villages = try c.decode([Village].self, forKey: .villages)
        activeVillageID = try c.decode(UUID.self, forKey: .activeVillageID)
        daily = try c.decodeIfPresent(DailyCounter.self, forKey: .daily) ?? DailyCounter()
        foundRelics = try c.decodeIfPresent(Set<String>.self, forKey: .foundRelics) ?? []
        expeditionWaiting = try c.decodeIfPresent(Bool.self, forKey: .expeditionWaiting) ?? false
        guard villages.contains(where: { $0.id == activeVillageID }) else {
            throw DecodingError.dataCorruptedError(
                forKey: .activeVillageID, in: c,
                debugDescription: "activeVillageID does not match any village")
        }
    }

    public static func fresh() -> GameState {
        let village = Village(region: .meadow)
        return GameState(villages: [village], activeVillageID: village.id)
    }
}

public enum GameEvent: Equatable, Sendable {
    case researched(village: UUID, category: Category, amount: Double)
    case buildingLevelUp(village: UUID, category: Category, level: Int)
    case villageLevelUp(village: UUID, level: Int)
    case relicFound(id: String, village: UUID)
    case expeditionWaiting
    case villageFounded(village: UUID, region: RegionID)
}

public struct Game: Sendable {
    public var state: GameState

    public init(state: GameState = .fresh()) {
        self.state = state
    }

    private var activeIndex: Int? {
        state.villages.firstIndex { $0.id == state.activeVillageID }
    }

    public mutating func apply(_ batch: DeletionBatch, calendar: Calendar,
                               rng: inout some RandomNumberGenerator) -> [GameEvent] {
        guard let idx = activeIndex else { return [] }
        let vid = state.villages[idx].id
        var village = state.villages[idx]
        var daily = state.daily
        var events: [GameEvent] = []
        var gained: [Category: Double] = [:]
        var levelUps: [GameEvent] = []
        var villageLevelUps: [GameEvent] = []

        var totalPoints = village.totalPoints
        var villageLevel = village.level
        for item in batch.items {
            let n = daily.next(at: item.receivedAt ?? batch.startedAt, calendar: calendar)
            let w = Scoring.weight(forNthFileOfDay: n)
            let c = item.category
            let before = Progression.buildingLevel(points: village.points[c] ?? 0)
            village.points[c, default: 0] += w
            gained[c, default: 0] += w
            let after = Progression.buildingLevel(points: village.points[c] ?? 0)
            if after > before {
                for lv in (before + 1)...after {
                    levelUps.append(.buildingLevelUp(village: vid, category: c, level: lv))
                }
            }

            // A later file in this batch must not rewrite who led at an earlier level-up.
            village.leader = Leader.leader(points: village.points, previous: village.leader)
            totalPoints += w
            let nextLevel = Progression.villageLevel(totalPoints: totalPoints)
            if nextLevel > villageLevel {
                for lv in (villageLevel + 1)...nextLevel {
                    if let leader = village.leader { village.landmarkHistory.append(leader) }
                    villageLevelUps.append(.villageLevelUp(village: vid, level: lv))
                }
                villageLevel = nextLevel
            }
        }

        for c in Category.allCases {
            if let amount = gained[c], amount > 0 {
                events.append(.researched(village: vid, category: c, amount: amount))
            }
        }
        events += levelUps
        events += villageLevelUps

        let found = RelicRoller.roll(batch: batch, alreadyFound: state.foundRelics,
                                     calendar: calendar, rng: &rng)
        if let id = found?.id {
            village.placedRelics.append(id)
            state.foundRelics.insert(id)
            events.append(.relicFound(id: id, village: vid))
        }

        state.villages[idx] = village
        state.daily = daily
        events += checkExpedition(available: RegionCatalog.shipped)
        return events
    }

    public mutating func checkExpedition(available: [RegionID]) -> [GameEvent] {
        guard let idx = activeIndex, state.villages[idx].level >= Progression.villageThresholds.count else {
            return []
        }
        let owned = Set(state.villages.map(\.region))
        guard let region = available.first(where: { !owned.contains($0) }) else {
            guard !state.expeditionWaiting else { return [] }
            state.expeditionWaiting = true
            return [.expeditionWaiting]
        }

        var village = Village(region: region)
        var events: [GameEvent] = [.villageFounded(village: village.id, region: region)]
        if state.expeditionWaiting {
            state.expeditionWaiting = false
            let supply = RelicCatalog.expeditionSupplyID
            if !state.foundRelics.contains(supply) {
                state.foundRelics.insert(supply)
                village.placedRelics.append(supply)
                events.append(.relicFound(id: supply, village: village.id))
            }
        }
        state.villages.append(village)
        state.activeVillageID = village.id
        return events
    }
}
