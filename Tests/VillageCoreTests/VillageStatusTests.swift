import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

private func state(_ points: [Category: Double], waiting: Bool = false) -> GameState {
    let village = Village(region: .meadow, points: points)
    return GameState(villages: [village], activeVillageID: village.id, expeditionWaiting: waiting)
}

@Suite struct VillageStatusTests {
    @Test func freshVillage() {
        let status = VillageStatus(state([:]), in: .ko)
        #expect(status.stage == "야영지")
        #expect(status.level == "Lv 1")
        #expect(status.next == "다음 단계까지 5점이 더 필요해요")
        #expect(status.research.map(\.category) == Category.allCases)
        #expect(status.research[0] == .init(category: .art, name: "미술 연구", level: "Lv 0",
                                            points: "0점", next: "다음 Lv까지 1점"))
    }

    @Test func midGame() {
        let status = VillageStatus(state([.art: 42, .history: 12.3, .tech: 0.3]), in: .ko)
        #expect(status.stage == "작은 마을")
        #expect(status.next == "다음 단계까지 5.4점이 더 필요해요")
        #expect(status.research[0].level == "Lv 3")
        #expect(status.research[0].points == "42점")
        #expect(status.research[0].next == "다음 Lv까지 28점")
        #expect(status.research[1].points == "12.3점")
        #expect(status.research[1].next == "다음 Lv까지 17.7점")
        #expect(status.research[3].next == "다음 Lv까지 0.7점")
    }

    @Test func english() {
        let status = VillageStatus(state([.art: 42, .music: 1]), in: .en)
        #expect(status.next == "17 pts to the next stage")
        #expect(status.research[0].points == "42 pts")
        #expect(status.research[0].next == "28 pts to next Lv")
        #expect(status.research[2].points == "1 pt")
        #expect(status.research[4].next == "1 pt to next Lv")
    }

    @Test func topLevels() {
        let waiting = VillageStatus(state([.art: 1200, .tech: 700], waiting: true), in: .ko)
        #expect(waiting.stage == "수도")
        #expect(waiting.next == "원정대가 길을 찾고 있어요")
        #expect(waiting.research[0].next == "최고 단계")
        #expect(waiting.research[0].points == "1,200점")
        #expect(VillageStatus(state([.art: 1900]), in: .ko).next == "최고 단계")
    }

    @Test func showsTheVillageThatIsGrowing() {
        let old = Village(region: .meadow, points: [.art: 1900]), new = Village(region: .snowpeak)
        let status = VillageStatus(GameState(villages: [old, new], activeVillageID: new.id), in: .ko)
        #expect(status.stage == "야영지")
    }

    /// Points add up in tenths, which binary fractions cannot hold exactly.
    @Test func adjustsForFractions() {
        let points = (0..<10).reduce(0.0) { sum, _ in sum + 0.1 }   // 0.9999999999999999
        #expect(VillageStatus.points(points, in: .ko) == "1점")
        #expect(VillageStatus.points(0.30000000000000004, in: .ko) == "0.3점")
        #expect(VillageStatus.points(0.04, in: .ko) == "0점")
        #expect(VillageStatus.remaining(0.04, in: .ko) == "0.1점")   // never "0 left"
        #expect(VillageStatus.remaining(17.700000000000003, in: .ko) == "17.7점")
    }

    @Test(arguments: [
        (-5.0, "연구 중 · 곧 끝나요", "Studying · almost done"),
        (60, "연구 중 · 곧 끝나요", "Studying · almost done"),
        (61, "연구 중 · 약 2분 남음", "Studying · about 2 min left"),
        (3540, "연구 중 · 약 59분 남음", "Studying · about 59 min left"),
        (3541, "연구 중 · 약 1시간 남음", "Studying · about 1 hr left"),
        (4800, "연구 중 · 약 1시간 20분 남음", "Studying · about 1 hr 20 min left"),
        (7200, "연구 중 · 약 2시간 남음", "Studying · about 2 hr left"),
    ])
    func timeLeft(seconds: Double, ko: String, en: String) {
        #expect(VillageStatus.studying(seconds, in: .ko) == ko)
        #expect(VillageStatus.studying(seconds, in: .en) == en)
    }

    @Test func aStudyShowsItsTimeInPlaceOfTheNextLevel() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var s = state([.art: 42, .history: 21])
        var study = Study(startedAt: now)
        study.add(.full)
        s.villages[0].studies[.art] = study
        let status = VillageStatus(s, now: now, in: .ko)
        #expect(status.research[0].points == "42점")
        #expect(status.research[0].next == "연구 중 · 약 10분 남음")
        #expect(status.research[1].next == "다음 Lv까지 9점")
        // Until the start is moved, a clock set back must not promise more than the study takes.
        #expect(VillageStatus(s, now: now.addingTimeInterval(-86_400), in: .ko).research[0].next == "연구 중 · 약 10분 남음")
    }

    @Test func pointsToNextBuildingLevel() {
        #expect(Progression.pointsToNextBuildingLevel(points: 0) == 1)
        #expect(Progression.pointsToNextBuildingLevel(points: 1) == 9)
        #expect(Progression.pointsToNextBuildingLevel(points: 899) == 1)
        #expect(Progression.pointsToNextBuildingLevel(points: 900) == nil)
    }

    @Test func screensWithTheSameNameAreNumbered() {
        #expect(ScreenNames.numbered(["LG", "Built-in"]) == ["LG", "Built-in"])
        #expect(ScreenNames.numbered(["LG", "Built-in", "LG"]) == ["LG (1)", "Built-in", "LG (2)"])
        #expect(ScreenNames.numbered([]) == [])
    }
}
