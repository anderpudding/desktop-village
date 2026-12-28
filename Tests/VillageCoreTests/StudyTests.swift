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
