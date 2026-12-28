import Testing
import Foundation
@testable import VillageCore

@Test(arguments: [(0, 10), (1, 10), (5, 26), (10, 46), (28, 118), (29, 120), (1000, 120)])
func researchTime(files: Int, minutes: Int) {
    #expect(ResearchTime.duration(files: files) == Double(minutes) * 60)
}

@Test func aStudyAddsUpItsFiles() {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    var study = Study(startedAt: start)
    for tier in [Scoring.Tier.minimal, .full, .reduced, .full] { study.add(tier) }
    #expect(study.fileCount == 4)
    #expect(study.weights == [1, 1, 0.3, 0.1])
    #expect(study.endsAt == start.addingTimeInterval(22 * 60))
    study.fixedDuration = 60
    #expect(study.endsAt == start.addingTimeInterval(60))
}

/// Only a damaged save can hold these.
@Test func negativeCountsAreNone() {
    var study = Study(startedAt: Date(timeIntervalSince1970: 1_800_000_000))
    study.full = -3
    study.reduced = 2
    study.minimal = -1
    #expect(study.fileCount == 2)
    #expect(study.weights == [0.3, 0.3])
}

/// A village with 42 points and one study, as a save holds them.
private func load(full: String = "1", reduced: String = "0", minimal: String = "0",
                  fixedDuration: String? = nil, startedAt: String = "0") throws -> Village {
    let fixed = fixedDuration.map { #","fixedDuration":\#($0)"# } ?? ""
    let json = """
    {"id":"\(UUID().uuidString)","points":{"art":42},"studies":{"art":{"startedAt":\(startedAt),\
    "full":\(full),"reduced":\(reduced),"minimal":\(minimal),"relics":[]\(fixed)}}}
    """
    return try JSONDecoder().decode(Village.self, from: Data(json.utf8))
}

@Test(arguments: ["-1", "1000001", "1000000000000", "9223372036854775807"])
func aDamagedCountCostsOnlyTheStudies(count: String) throws {
    for village in [try load(full: count), try load(reduced: count), try load(minimal: count)] {
        #expect(village.points == [VillageCore.Category.art: 42])
        #expect(village.studies.isEmpty)
    }
}

@Test(arguments: ["-1", "86401", "1e10", "1e300"])
func aDamagedDurationCostsOnlyTheStudies(seconds: String) throws {
    let village = try load(fixedDuration: seconds)
    #expect(village.points == [VillageCore.Category.art: 42])
    #expect(village.studies.isEmpty)
}

@Test func theLimitsThemselvesAreRead() throws {
    let most = try load(full: "1000000", reduced: "1000000", minimal: "1000000", fixedDuration: "86400")
    #expect(most.studies[.art]?.fileCount == 3_000_000)
    #expect(most.studies[.art]?.duration == 86_400)
    let none = try load(full: "0", fixedDuration: "0")
    #expect(none.studies[.art]?.fileCount == 0)
    #expect(none.studies[.art]?.duration == 0)
}

@Test func countsStopAtTheLimit() throws {
    var study = Study(startedAt: Date(timeIntervalSince1970: 1_800_000_000))
    study.full = 999_999
    study.reduced = 1_000_000
    study.minimal = 1_000_000
    for tier in [Scoring.Tier.full, .full, .reduced, .minimal] { study.add(tier) }
    #expect(study.full == 1_000_000 && study.reduced == 1_000_000 && study.minimal == 1_000_000)
    #expect(try JSONDecoder().decode(Study.self, from: JSONEncoder().encode(study)) == study)
}

/// A start far from any real date is harmless: it is moved to now, or the study has long ended.
@Test(arguments: ["1e300", "-1e300", "1.7976931348623157e308", "-1.7976931348623157e308"])
func anExtremeStartStallsNothing(startedAt: String) throws {
    var village = try load(startedAt: startedAt)
    village.region = .meadow
    var game = Game(state: GameState(villages: [village], activeVillageID: village.id))
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    _ = VillageStatus(game.state, now: now)
    _ = game.completeStudies(now: now)
    _ = VillageStatus(game.state, now: now)
    _ = game.completeStudies(now: now.addingTimeInterval(7200))
    #expect(game.state.villages[0].studies.isEmpty)
    #expect(game.state.villages[0].points[.art] == 43)
}
