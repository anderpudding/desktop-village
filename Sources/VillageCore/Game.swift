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
        // Counting today's files afresh is better than losing the villages.
        daily = (try? c.decodeIfPresent(DailyCounter.self, forKey: .daily)) ?? DailyCounter()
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

    /// Also true when a study began in the future: the clock was set back, and its wait has to start again.
    public func hasDueStudy(now: Date) -> Bool {
        villages.contains { $0.studies.values.contains { $0.endsAt <= now || $0.startedAt > now } }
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
    private let fixedDuration: TimeInterval?

    public init(state: GameState = .fresh(), fixedDuration: TimeInterval? = nil) {
        self.state = state
        self.fixedDuration = fixedDuration
    }

    private var activeIndex: Int? {
        state.villages.firstIndex { $0.id == state.activeVillageID }
    }

    /// Begins a study for each kind of file, or adds to the one under way. Returns the events of studies
    /// that had already ended, as those take no more files.
    public mutating func apply(_ batch: DeletionBatch, now: Date, calendar: Calendar,
                               rng: inout some RandomNumberGenerator) -> [GameEvent] {
        let events = completeStudies(now: now)
        // Only now: completing studies can found a new village.
        guard let idx = activeIndex else { return events }
        var village = state.villages[idx]
        var daily = state.daily
        let isFirstTidy = village.totalPoints == 0 && village.studies.isEmpty
        let newStudy = Study(startedAt: now, fixedDuration: fixedDuration ?? (isFirstTidy ? ResearchTime.firstTidy : nil))
        for item in batch.items {
            let n = daily.next(at: item.receivedAt ?? batch.startedAt, calendar: calendar)
            village.studies[item.category, default: newStudy].add(Scoring.tier(forNthFileOfDay: n))
        }

        // Rolled now, as the conditions need the files, which are not saved.
        let waiting = state.villages.flatMap { $0.studies.values.flatMap(\.relics) }
        if let find = RelicRoller.roll(batch: batch, alreadyFound: state.foundRelics.union(waiting),
                                       calendar: calendar, rng: &rng) {
            village.studies[find.category, default: newStudy].relics.append(find.id)
        }

        state.villages[idx] = village
        state.daily = daily
        return events
    }

    /// Grants what every study that has ended brought to light, in all villages.
    public mutating func completeStudies(now: Date) -> [GameEvent] {
        var due: [(village: Int, order: Int, category: Category, study: Study)] = []
        for idx in state.villages.indices {
            for (order, c) in Category.allCases.enumerated() {
                guard var study = state.villages[idx].studies[c] else { continue }
                if study.startedAt > now {
                    // The clock was set back: wait again rather than for days.
                    study.startedAt = now
                    state.villages[idx].studies[c] = study
                }
                if study.endsAt <= now { due.append((idx, order, c, study)) }
            }
        }
        guard !due.isEmpty else { return [] }
        due.sort { ($0.study.endsAt, $0.order) < ($1.study.endsAt, $1.order) }

        var events: [GameEvent] = []
        for d in due { events += complete(d.study, of: d.category, inVillageAt: d.village) }
        return events + checkExpedition(available: RegionCatalog.shipped)
    }

    private mutating func complete(_ study: Study, of c: Category, inVillageAt idx: Int) -> [GameEvent] {
        var village = state.villages[idx]
        let vid = village.id
        village.studies[c] = nil

        var gained = 0.0
        var levelUps: [GameEvent] = []
        var villageLevelUps: [GameEvent] = []
        var totalPoints = village.totalPoints
        var villageLevel = village.level
        for w in study.weights {
            let before = village.buildingLevel(c)
            village.points[c, default: 0] += w
            gained += w
            let after = village.buildingLevel(c)
            if after > before {
                for lv in (before + 1)...after {
                    levelUps.append(.buildingLevelUp(village: vid, category: c, level: lv))
                }
            }

            // A later file in this study must not rewrite who led at an earlier level-up.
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

        var events: [GameEvent] = []
        if gained > 0 { events.append(.researched(village: vid, category: c, amount: gained)) }
        events += levelUps
        events += villageLevelUps
        for id in study.relics where state.foundRelics.insert(id).inserted {
            village.placedRelics.append(id)
            events.append(.relicFound(id: id, village: vid))
        }
        state.villages[idx] = village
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
