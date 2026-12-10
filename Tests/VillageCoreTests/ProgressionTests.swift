import Testing
import Foundation
@testable import VillageCore

@Suite struct ProgressionTests {
    @Test func weights() {
        #expect(Scoring.weight(forNthFileOfDay: 1) == 1.0)
        #expect(Scoring.weight(forNthFileOfDay: 30) == 1.0)
        #expect(Scoring.weight(forNthFileOfDay: 31) == 0.3)
        #expect(Scoring.weight(forNthFileOfDay: 100) == 0.3)
        #expect(Scoring.weight(forNthFileOfDay: 101) == 0.1)
    }

    @Test func villageLevels() {
        #expect(Progression.villageLevel(totalPoints: 0) == 1)
        #expect(Progression.villageLevel(totalPoints: 4.99) == 1)
        #expect(Progression.villageLevel(totalPoints: 5) == 2)
        #expect(Progression.villageLevel(totalPoints: 59.9) == 2)
        #expect(Progression.villageLevel(totalPoints: 60) == 3)
        #expect(Progression.villageLevel(totalPoints: 1799) == 7)
        #expect(Progression.villageLevel(totalPoints: 1800) == 8)
        #expect(Progression.villageLevel(totalPoints: 10_000) == 8)
        #expect(Progression.pointsToNextVillageLevel(totalPoints: 0) == 5)
        #expect(Progression.pointsToNextVillageLevel(totalPoints: 1800) == nil)
    }

    @Test func buildingLevels() {
        #expect(Progression.buildingLevel(points: 0) == 0)
        #expect(Progression.buildingLevel(points: 0.3) == 0)
        #expect(Progression.buildingLevel(points: 1) == 1)
        #expect(Progression.buildingLevel(points: 900) == 8)
    }

    @Test func paceSimulation() {
        func level(afterDays d: Int) -> Int {
            Progression.villageLevel(totalPoints: Double(d) * 10)
        }
        #expect(level(afterDays: 1) >= 2)
        #expect(level(afterDays: 7) == 3)
        #expect(level(afterDays: 30) == 5)
        #expect(level(afterDays: 90) == 7)
        #expect(level(afterDays: 180) == 8)
    }

    @Test func bulkDayIsDamped() {
        let total = (1...1000).reduce(0.0) { $0 + Scoring.weight(forNthFileOfDay: $1) }
        #expect(abs(total - 141) < 1e-6)
    }
}
