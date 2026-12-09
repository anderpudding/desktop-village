import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

private struct Metrics: ArtMetrics {
    var building = 48, landmark = 48, house = 48, tree = 48, relic = 48
    func width(of kind: PlacedKind, landmark _: LandmarkAppearance) -> Int {
        switch kind {
        case .landmark: return landmark
        case .building: return building
        case .house: return house
        case .tree: return tree
        case .relic: return relic
        }
    }
}

private let appearance = LandmarkAppearance(stage: 3, base: .art, accents: [.music])
private let allLevels: [Category: Int] = Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, 1) })

private func isBuilding(_ k: PlacedKind) -> Bool { if case .building = k { return true }; return false }
private func isHouse(_ k: PlacedKind) -> Bool { if case .house = k { return true }; return false }
private func isTree(_ k: PlacedKind) -> Bool { if case .tree = k { return true }; return false }
private func isRelic(_ k: PlacedKind) -> Bool { if case .relic = k { return true }; return false }

private func compute(level: Int = 3, levels: [Category: Int] = allLevels, leader: Category? = .tech,
                     relics: [String] = [], width: Int, metrics: Metrics) -> [PlacedItem] {
    VillageLayout.compute(level: level, buildingLevels: levels, leader: leader, landmark: appearance,
                          relics: relics, sceneWidth: width, metrics: metrics)
}

@Suite struct LayoutTests {
    @Test func counts() {
        #expect((1...8).map { VillageLayout.houseCount(level: $0) } == [1, 2, 4, 6, 8, 10, 12, 14])
        #expect((1...8).map { VillageLayout.villagerCount(level: $0) } == [4, 6, 8, 10, 12, 14, 16, 18])
        #expect(VillageLayout.houseCount(level: 0) == 1)
        #expect(VillageLayout.houseCount(level: 99) == 14)
        #expect(VillageLayout.villagerCount(level: -3) == 4)
        #expect(VillageLayout.villagerCount(level: 99) == 18)
    }

    @Test func layoutInvariants() {
        let metrics = Metrics(building: 40, landmark: 48, house: 20, tree: 12, relic: 12)
        for level in 1...8 {
            for leader in Category.allCases {
                let items = compute(level: level, leader: leader, relics: ["a", "b"], width: 400, metrics: metrics)
                let sorted = items.sorted { $0.x < $1.x }
                for (a, b) in zip(sorted, sorted.dropFirst()) { #expect(a.x + a.width <= b.x) }
                for i in items { #expect(i.x >= 0 && i.x + i.width <= 400) }
                let lm = items.first { $0.kind == .landmark }!
                #expect(abs(lm.x + lm.width / 2 - 200) <= 2)
                let right = sorted[sorted.firstIndex(of: lm)! + 1]
                #expect(right.kind == .building(leader, level: 1))
                #expect(items.filter { isBuilding($0.kind) }.count == 6)
            }
        }
    }

    @Test func layoutAtMaxArtWidthKeepsAllBuildings() {
        let items = compute(level: 8, relics: ["a"], width: 400, metrics: Metrics())
        #expect(items.filter { isBuilding($0.kind) }.count == 6)
        let sorted = items.sorted { $0.x < $1.x }
        for (a, b) in zip(sorted, sorted.dropFirst()) { #expect(a.x + a.width <= b.x) }
        for i in items { #expect(i.x >= 0 && i.x + i.width <= 400) }
    }

    @Test func layoutDropsHousesWhenNarrow() {
        let m = Metrics(building: 14, landmark: 24, house: 10, tree: 6, relic: 6)
        let wide = compute(level: 8, width: 1000, metrics: m)
        let narrow = compute(level: 8, width: 200, metrics: m)
        #expect(narrow.filter { isBuilding($0.kind) }.count == 6)
        #expect(wide.filter { isHouse($0.kind) }.count == 14)
        let nh = narrow.filter { isHouse($0.kind) }.count
        #expect(nh < 14)
        for i in narrow { #expect(i.x >= 4 && i.x + i.width <= 196) }
        let sorted = narrow.sorted { $0.x < $1.x }
        for (a, b) in zip(sorted, sorted.dropFirst()) { #expect(a.x + a.width <= b.x) }
    }

    @Test func dropOrderHousesThenTreesThenRelics() {
        let m = Metrics(building: 14, landmark: 24, house: 10, tree: 6, relic: 6)
        let relics = ["r1", "r2", "r3", "r4"]
        var prev: (h: Int, t: Int, r: Int)?
        for w in stride(from: 600, through: 60, by: -20) {
            let items = compute(level: 8, relics: relics, width: w, metrics: m)
            let cur = (items.filter { isHouse($0.kind) }.count, items.filter { isTree($0.kind) }.count,
                       items.filter { isRelic($0.kind) }.count)
            if let p = prev {
                if cur.2 < p.r { #expect(cur.0 == 0 && cur.1 == 0) }   // relic lost only after houses and trees are gone
                if cur.1 < p.t { #expect(cur.0 == 0) }
            }
            // oldest relic is dropped first: survivors are a suffix
            let kept = items.compactMap { i -> String? in if case .relic(let id) = i.kind { return id } else { return nil } }
            #expect(Set(kept) == Set(relics.suffix(kept.count)))
            prev = cur
        }
    }

    @Test func landmarkAndBuildingsNeverDroppedEvenWhenTiny() {
        let m = Metrics()
        let items = compute(level: 8, relics: ["a", "b"], width: 100, metrics: m)
        #expect(items.filter { isBuilding($0.kind) }.count == 6)
        #expect(items.contains { $0.kind == .landmark })
        #expect(!items.contains { isHouse($0.kind) || isTree($0.kind) || isRelic($0.kind) })
        let sorted = items.sorted { $0.x < $1.x }
        for (a, b) in zip(sorted, sorted.dropFirst()) { #expect(a.x + a.width <= b.x) }
        let lm = items.first { $0.kind == .landmark }!
        #expect(abs(lm.x + lm.width / 2 - 50) <= 2)
    }

    @Test func onlyLevelledBuildingsAndNoLeaderCases() {
        let m = Metrics(building: 20, landmark: 30, house: 10, tree: 6, relic: 6)
        let items = compute(levels: [.art: 2, .tech: 0, .music: 1], leader: nil, width: 400, metrics: m)
        let kinds = items.map(\.kind).filter(isBuilding)
        #expect(kinds.count == 2)
        #expect(kinds.contains(.building(.art, level: 2)))
        #expect(kinds.contains(.building(.music, level: 1)))
    }

    @Test func degenerateInputsDoNotCrash() {
        let m = Metrics()
        _ = compute(width: 0, metrics: m)
        _ = compute(width: -50, metrics: m)
        _ = compute(level: -4, width: 400, metrics: m)
        let none = compute(levels: [:], leader: .art, width: 400, metrics: m)
        #expect(none.contains { $0.kind == .landmark })
    }

    @Test func deliveriesGoToTheCategoryThenTheLeaderThenTheLandmark() {
        let items = [PlacedItem(kind: .building(.music, level: 2), x: 10, width: 20),
                     PlacedItem(kind: .landmark, x: 100, width: 50),
                     PlacedItem(kind: .building(.tech, level: 1), x: 200, width: 15)]
        func x(_ c: Category, leader: Category?, _ items: [PlacedItem]) -> Double? {
            VillageLayout.deliveryX(for: c, leader: leader, items: items)
        }
        #expect(x(.music, leader: .tech, items) == 20)          // its own building
        #expect(x(.art, leader: .tech, items) == 207.5)         // none yet: the leader's
        #expect(x(.art, leader: .history, items) == 125)        // the leader has none either: the landmark
        #expect(x(.art, leader: nil, items) == 125)
        #expect(x(.art, leader: .tech, []) == nil)
    }
}
