import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

private func seoul() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return c
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 14) -> Date {
    seoul().date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

private let none = NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false)

/// Neutral items: no relic condition matches (size 10, unknown dates, no flags, ext not special).
private func items(_ n: Int, _ category: Category, ext: String = "xyz") -> [DeletedItem] {
    (0..<n).map {
        DeletedItem(category: category, ext: ext, sizeBytes: 10, isDirectory: false,
                    createdAt: nil, modifiedAt: nil, nameFlags: none, identity: $0)
    }
}

/// A Wednesday afternoon: no weekday/hour/day relic conditions match.
private let wed = date(2026, 3, 11, 14)

private func batch(_ n: Int, _ c: Category, at: Date = wed) -> DeletionBatch {
    DeletionBatch(items: items(n, c), startedAt: at)
}

private func freshGame() -> Game { Game(state: .fresh()) }

private func level8Game() -> Game {
    var g = freshGame()
    var rng = SeededRNG(seed: 1)
    // 1800 points of tech across many days (30 per day at full weight, so use many days).
    var day = 0
    while g.state.villages[0].totalPoints < 1800 {
        day += 1
        _ = g.applyAndFinish(batch(30, .tech, at: wed.addingTimeInterval(Double(day) * 86_400)),
                             calendar: seoul(), rng: &rng)
    }
    return g
}

@Suite struct GameTests {
    @Test func freshState() {
        let s = GameState.fresh()
        #expect(s.schemaVersion == 1)
        #expect(s.villages.count == 1)
        #expect(s.villages[0].region == .meadow)
        #expect(s.villages[0].level == 1)
        #expect(s.foundRelics.isEmpty)
        #expect(s.villages.contains { $0.id == s.activeVillageID })
        #expect(!s.expeditionWaiting)
    }

    @Test func applyScoresActiveVillage() {
        var g = freshGame()
        var rng = SeededRNG(seed: 1)
        let events = g.applyAndFinish(batch(3, .art), calendar: seoul(), rng: &rng)
        let v = g.state.villages[0]
        #expect(v.points[.art] == 3.0)
        #expect(events.contains(.buildingLevelUp(village: v.id, category: .art, level: 1)))
        #expect(events.contains(.researched(village: v.id, category: .art, amount: 3.0)))
        #expect(v.buildingLevel(.art) == 1)
    }

    @Test func aBatchAcrossMidnightResetsDailyScoringForNewDayFiles() throws {
        let midnight = date(2027, 1, 1, 0)
        var game = freshGame()
        game.state.daily = DailyCounter(day: "2026-12-31", count: 100)
        var intake = DeletionIntake()
        _ = intake.take(items(1, .art), at: midnight.addingTimeInterval(-1), paused: false)
        let newDayFiles = items(10, .tech).map { item in
            var item = item
            item.identity += 1
            return item
        }
        _ = intake.take(newDayFiles, at: midnight.addingTimeInterval(0.5), paused: false)
        let pending = intake.flush(now: midnight.addingTimeInterval(3))
        let batch = try #require(pending)
        var rng = SeededRNG(seed: 1)
        _ = game.applyAndFinish(batch, calendar: seoul(), rng: &rng)

        #expect(game.state.villages[0].points[.art] == 0.1)
        #expect(game.state.villages[0].points[.tech] == 10)
        #expect(game.state.daily == DailyCounter(day: "2027-01-01", count: 10))
    }

    @Test func landmarkHistoryRecordsLeaderPerLevelUp() {
        var g = freshGame()
        var rng = SeededRNG(seed: 1)
        let e1 = g.applyAndFinish(batch(6, .art), calendar: seoul(), rng: &rng)
        #expect(g.state.villages[0].level == 2)
        #expect(g.state.villages[0].landmarkHistory == [.art])
        #expect(e1.contains(.villageLevelUp(village: g.state.villages[0].id, level: 2)))

        // Same day: 60 tech with decay -> 6 + 24 + 10.8... = 40.8, still Lv2.
        _ = g.applyAndFinish(batch(60, .tech), calendar: seoul(), rng: &rng)
        #expect(g.state.villages[0].level == 2)
        #expect(g.state.villages[0].landmarkHistory == [.art])

        // Next day: 60 more tech at full-ish weight -> Lv3, leader is now tech.
        let e3 = g.applyAndFinish(batch(60, .tech, at: wed.addingTimeInterval(86_400)), calendar: seoul(), rng: &rng)
        #expect(g.state.villages[0].level == 3)
        #expect(g.state.villages[0].landmarkHistory == [.art, .tech])
        #expect(e3.contains(.villageLevelUp(village: g.state.villages[0].id, level: 3)))
    }

    @Test func multiLevelBatchAppendsLeaderOncePerLevel() {
        var g = freshGame()
        var rng = SeededRNG(seed: 1)
        // 200 files in one batch: 30 + 21 + 10 = 61 points -> Lv1 to Lv3, two level-ups at once.
        let events = g.applyAndFinish(batch(200, .music), calendar: seoul(), rng: &rng)
        #expect(g.state.villages[0].level == 3)
        #expect(g.state.villages[0].landmarkHistory == [.music, .music])
        #expect(events.filter { if case .villageLevelUp = $0 { true } else { false } }.count == 2)

        var h = freshGame()
        h.state.villages[0].points[.tech] = 50
        let ev = h.applyAndFinish(batch(30, .music), calendar: seoul(), rng: &rng)
        // 50 -> 80: crosses 60 only (Lv2 -> Lv3); leader is tech (50 > 30).
        #expect(h.state.villages[0].level == 3)
        #expect(h.state.villages[0].landmarkHistory == [.tech])
        #expect(ev.contains(.villageLevelUp(village: h.state.villages[0].id, level: 3)))
    }

    @Test func landmarkHistoryDoesNotDependOnBatchBoundaries() {
        let initial = GameState.fresh()
        var combined = Game(state: initial), split = Game(state: initial)
        var combinedRNG = SeededRNG(seed: 1), splitRNG = SeededRNG(seed: 1)
        let art = items(5, .art), tech = items(195, .tech)
        let events = combined.applyAndFinish(DeletionBatch(items: art + tech, startedAt: wed),
                                             calendar: seoul(), rng: &combinedRNG)
        _ = split.applyAndFinish(DeletionBatch(items: art, startedAt: wed), calendar: seoul(), rng: &splitRNG)
        _ = split.applyAndFinish(DeletionBatch(items: tech, startedAt: wed), calendar: seoul(), rng: &splitRNG)

        let village = combined.state.villages[0]
        #expect(village.level == 3)
        #expect(village.leader == .tech)
        #expect(village.landmarkHistory == [.art, .tech])
        #expect(village == split.state.villages[0])
        let growth = events.filter { if case .villageLevelUp = $0 { true } else { false } }
        #expect(growth == [.villageLevelUp(village: village.id, level: 2),
                           .villageLevelUp(village: village.id, level: 3)])
    }

    @Test func studiesThatEndTogetherCountInDeclarationOrder() {
        var game = freshGame()
        var rng = SeededRNG(seed: 1)
        let batch = DeletionBatch(items: items(3, .tech) + items(3, .art), startedAt: wed)
        _ = game.applyAndFinish(batch, calendar: seoul(), rng: &rng)

        #expect(game.state.villages[0].leader == .art)
        #expect(game.state.villages[0].landmarkHistory == [.art])
    }

    @Test func expeditionWaitsWithoutRegion() {
        var g = level8Game()
        var rng = SeededRNG(seed: 1)
        #expect(g.state.expeditionWaiting)
        #expect(g.state.villages[0].level == 8)
        let before = g.state.villages[0].totalPoints
        let events = g.applyAndFinish(batch(10, .tech, at: wed.addingTimeInterval(500 * 86_400)),
                                      calendar: seoul(), rng: &rng)
        #expect(!events.contains(.expeditionWaiting))
        #expect(g.state.villages[0].totalPoints > before)
        #expect(g.state.villages[0].level == 8)
        #expect(g.state.villages.count == 1)
    }

    @Test func expeditionWaitingEventExactlyOnce() {
        var g = freshGame()
        var rng = SeededRNG(seed: 1)
        var all: [GameEvent] = []
        var day = 0
        while g.state.villages[0].totalPoints < 1800 {
            day += 1
            all += g.applyAndFinish(batch(30, .tech, at: wed.addingTimeInterval(Double(day) * 86_400)),
                                    calendar: seoul(), rng: &rng)
        }
        all += g.applyAndFinish(batch(5, .tech, at: wed.addingTimeInterval(Double(day + 1) * 86_400)),
                                calendar: seoul(), rng: &rng)
        #expect(all.filter { $0 == .expeditionWaiting }.count == 1)
    }

    @Test func expeditionFoundsWhenRegionShips() {
        var g = level8Game()
        let events = g.checkExpedition(available: [.meadow, .snowpeak])
        #expect(g.state.villages.count == 2)
        let v = g.state.villages.first { $0.id == g.state.activeVillageID }!
        #expect(v.region == .snowpeak)
        #expect(v.level == 1)
        #expect(v.totalPoints == 0)
        #expect(g.state.foundRelics.contains("expedition_supplies"))
        #expect(v.placedRelics.contains("expedition_supplies"))
        #expect(!g.state.expeditionWaiting)
        #expect(events.contains(.villageFounded(village: v.id, region: .snowpeak)))
        #expect(events.contains(.relicFound(id: "expedition_supplies", village: v.id)))
    }

    @Test func expeditionWithoutWaitNoSupply() {
        var g = freshGame()
        g.state.villages[0].points[.tech] = 1800
        let events = g.checkExpedition(available: [.meadow, .snowpeak])
        #expect(g.state.villages.count == 2)
        #expect(!g.state.foundRelics.contains("expedition_supplies"))
        #expect(!events.contains { if case .relicFound = $0 { true } else { false } })
    }

    @Test func expeditionNoopBelowLevel8() {
        var g = freshGame()
        let events = g.checkExpedition(available: [.meadow, .snowpeak])
        #expect(events.isEmpty)
        #expect(g.state.villages.count == 1)
        #expect(!g.state.expeditionWaiting)
    }

    @Test func hugeBatchIsFast() {
        let growth = growth(from: 500, to: 2000) { n in
            var g = freshGame()
            var rng = SeededRNG(seed: 1)
            _ = g.applyAndFinish(batch(n, .tech), calendar: seoul(), rng: &rng)
        }
        #expect(growth < 10)   // 4 would be in step with the files, 16 their square
    }

    @Test func relicsAreRolledAndPlaced() {
        let empty = DeletedItem(category: .mystic, ext: "xyz", sizeBytes: 0, isDirectory: false,
                                createdAt: nil, modifiedAt: nil, nameFlags: none, identity: 1)
        var found = false
        for seed in 0..<50 as Range<UInt64> {
            var g = freshGame()
            var r = SeededRNG(seed: seed)
            let ev = g.applyAndFinish(DeletionBatch(items: [empty], startedAt: wed), calendar: seoul(), rng: &r)
            if ev.contains(.relicFound(id: "empty_box", village: g.state.activeVillageID)) {
                #expect(g.state.foundRelics.contains("empty_box"))
                #expect(g.state.villages[0].placedRelics == ["empty_box"])
                found = true
                break
            }
        }
        #expect(found)
    }

    @Test func codableRoundTripAndShape() throws {
        var g = freshGame()
        var rng = SeededRNG(seed: 1)
        _ = g.applyAndFinish(batch(3, .art), calendar: seoul(), rng: &rng)
        let data = try JSONEncoder().encode(g.state)
        let back = try JSONDecoder().decode(GameState.self, from: data)
        #expect(back == g.state)

        let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let village = (obj["villages"] as! [[String: Any]])[0]
        let points = village["points"] as? [String: Double]
        #expect(points?["art"] == 3.0)
    }

    @Test func decodeToleratesMissingOptionalKeys() throws {
        let id = UUID()
        let json = """
        {"schemaVersion":1,"activeVillageID":"\(id.uuidString)","villages":[{"id":"\(id.uuidString)"}]}
        """
        let s = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        #expect(s.villages[0].region == .meadow)
        #expect(s.villages[0].points.isEmpty)
        #expect(s.foundRelics.isEmpty)
        #expect(!s.expeditionWaiting)
        #expect(s.villages[0].studies.isEmpty)
    }

    @Test func studiesSurviveASave() throws {
        var state = GameState.fresh()
        var study = Study(startedAt: wed, fixedDuration: 60)
        study.add(.full)
        study.relics = ["empty_box"]
        state.villages[0].studies[.art] = study
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(GameState.self, from: data) == state)
    }

    @Test func unreadableStudiesDoNotCostTheVillage() throws {
        let id = UUID().uuidString
        let json = """
        {"schemaVersion":1,"activeVillageID":"\(id)","villages":[{"id":"\(id)","points":{"art":42},\
        "studies":{"alchemy":{"startedAt":"soon"}}}]}
        """
        let state = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        #expect(state.villages[0].points[.art] == 42)
        #expect(state.villages[0].studies.isEmpty)
    }

    @Test func decodeRejectsMissingActiveVillage() {
        let json = """
        {"schemaVersion":1,"activeVillageID":"\(UUID().uuidString)","villages":[{"id":"\(UUID().uuidString)"}]}
        """
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        }
    }

    @Test func decodeRequiresSchemaVersion() {
        let id = UUID()
        let json = """
        {"activeVillageID":"\(id.uuidString)","villages":[{"id":"\(id.uuidString)"}]}
        """
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        }
    }
}
