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

private func later(_ minutes: Double) -> Date { wed.addingTimeInterval(minutes * 60) }

/// Past its first tidy-up.
private func started() -> Game {
    var g = Game(state: .fresh())
    g.state.villages[0].points[.trade] = 1
    return g
}

private func throwAway(_ game: inout Game, _ batch: DeletionBatch, at: Date) -> [GameEvent] {
    var rng = SeededRNG(seed: 1)
    return game.apply(batch, now: at, calendar: seoul(), rng: &rng)
}

@Test func pointsArriveOnceWhenTheStudyEnds() {
    var g = started()
    let id = g.state.activeVillageID
    #expect(throwAway(&g, batch(3, .art), at: wed).isEmpty)             // 18 minutes
    #expect(g.state.villages[0].points[.art] == nil)
    #expect(!g.state.hasDueStudy(now: later(17.9)))
    #expect(g.completeStudies(now: later(17.9)).isEmpty)
    #expect(g.state.hasDueStudy(now: later(18)))
    let events = g.completeStudies(now: later(18))
    #expect(events.contains(.researched(village: id, category: .art, amount: 3)))
    #expect(events.contains(.buildingLevelUp(village: id, category: .art, level: 1)))
    #expect(g.state.villages[0].points[.art] == 3)
    #expect(g.state.villages[0].studies.isEmpty)
    #expect(g.completeStudies(now: later(19)).isEmpty)
}

@Test func moreFilesJoinTheStudyUnderWay() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    _ = throwAway(&g, batch(1, .art), at: later(9))
    #expect(g.state.villages[0].studies[.art]?.endsAt == later(14))
    _ = throwAway(&g, batch(100, .art), at: later(13))
    #expect(g.state.villages[0].studies[.art]?.endsAt == later(120))    // never past two hours from the start
}

@Test func filesThrownAwayAsAStudyEndsBeginANewOne() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    let events = throwAway(&g, batch(1, .art), at: later(10))
    #expect(events.contains(.researched(village: g.state.activeVillageID, category: .art, amount: 1)))
    #expect(g.state.villages[0].points[.art] == 1)
    #expect(g.state.villages[0].studies[.art]?.startedAt == later(10))
    #expect(g.state.villages[0].studies[.art]?.fileCount == 1)
}

@Test func theFirstTidyUpTakesAMinute() {
    var g = Game(state: .fresh())
    _ = throwAway(&g, DeletionBatch(items: items(3, .art) + items(40, .tech), startedAt: wed), at: wed)
    _ = throwAway(&g, batch(5, .art), at: wed.addingTimeInterval(30))
    _ = throwAway(&g, batch(1, .music), at: wed.addingTimeInterval(30))
    let studies = g.state.villages[0].studies
    #expect(studies[.art]?.endsAt == later(1))
    #expect(studies[.tech]?.endsAt == later(1))
    #expect(studies[.music]?.duration == 600)                           // no longer the first
    _ = g.completeStudies(now: later(1))
    _ = throwAway(&g, batch(1, .art), at: later(2))
    #expect(g.state.villages[0].studies[.art]?.duration == 600)
}

@Test func theDayOfThrowingAwayCounts() {
    let night = date(2026, 3, 11, 23)
    var g = started()
    _ = throwAway(&g, batch(40, .art, at: night), at: night)            // ends at 1 in the morning
    _ = g.completeStudies(now: night.addingTimeInterval(7200))
    #expect(abs((g.state.villages[0].points[.art] ?? 0) - 33) < 1e-6)
    #expect(g.state.daily == DailyCounter(day: "2026-03-11", count: 40))
}

@Test func studiesThatEndedMeanwhileCountInTheOrderTheyEnded() {
    var g = started()
    g.state.villages[0].points = [:]                                    // so that 5 points are the next level
    var long = Study(startedAt: wed), short = Study(startedAt: wed)
    for _ in 0..<10 { long.add(.full) }
    for _ in 0..<5 { short.add(.full) }
    g.state.villages[0].studies = [.art: long, .tech: short]
    _ = g.completeStudies(now: later(600))
    #expect(g.state.villages[0].landmarkHistory == [.tech])
}

@Test func aRelicWaitsForItsStudyAndIsNotFoundTwice() {
    let empty = DeletedItem(category: .mystic, ext: "xyz", sizeBytes: 0, isDirectory: false,
                            createdAt: nil, modifiedAt: nil, nameFlags: none, identity: 1)
    struct AlwaysZero: RandomNumberGenerator { mutating func next() -> UInt64 { 0 } }
    var rng = AlwaysZero()
    var g = started()
    for minute in [0.0, 1] {
        _ = g.apply(DeletionBatch(items: [empty], startedAt: later(minute)), now: later(minute), calendar: seoul(), rng: &rng)
    }
    #expect(g.state.foundRelics.isEmpty)
    #expect(g.state.villages[0].studies[.mystic]?.relics == ["empty_box"])
    let events = g.completeStudies(now: later(14))
    #expect(events.filter { $0 == .relicFound(id: "empty_box", village: g.state.activeVillageID) }.count == 1)
    #expect(g.state.foundRelics == ["empty_box"])
    #expect(g.state.villages[0].placedRelics == ["empty_box"])
}

@Test func aClockSetBackStartsTheWaitAgain() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    let earlier = wed.addingTimeInterval(-86_400)
    #expect(g.state.hasDueStudy(now: earlier))
    #expect(g.completeStudies(now: earlier).isEmpty)
    #expect(g.state.villages[0].studies[.art]?.startedAt == earlier)
    #expect(!g.completeStudies(now: earlier.addingTimeInterval(600)).isEmpty)
}

@Test func aVillageLeftBehindStillFinishesItsStudies() {
    var g = started()
    let old = g.state.activeVillageID
    _ = throwAway(&g, batch(1, .art), at: wed)
    let new = Village(region: .snowpeak)
    g.state.villages.append(new)
    g.state.activeVillageID = new.id
    let events = g.completeStudies(now: later(10))
    #expect(events.contains(.researched(village: old, category: .art, amount: 1)))
    #expect(g.state.villages[0].points[.art] == 1)
    #expect(g.state.villages[1].points.isEmpty)
}

@Test func aFixedDurationReplacesEveryOther() {
    var state = GameState.fresh()
    state.villages[0].points[.trade] = 1
    for start in [state, .fresh()] {
        var g = Game(state: start, fixedDuration: 15)
        _ = throwAway(&g, batch(40, .art), at: wed)
        #expect(g.state.villages[0].studies[.art]?.duration == 15)
    }
}
