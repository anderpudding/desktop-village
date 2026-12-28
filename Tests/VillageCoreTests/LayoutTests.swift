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

/// Buildings that become wider as they grow: about as wide as the stand-in art, or as wide as docs/art-format.md
/// allows the final art to be.
private struct GrowingArt: ArtMetrics {
    var isFinal = false

    func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int {
        switch kind {
        case .landmark: return isFinal ? 46 + 8 * landmark.stage : 36 + 7 * (landmark.stage - 1)
        case .building(_, let level): return isFinal ? 48 : [16, 20, 23, 26, 32, 36, 44, 48][min(max(level, 1), 8) - 1]
        case .house(let variant, _): return isFinal ? 14 : [13, 14, 12][variant % 3]
        case .tree: return isFinal ? 10 : 9
        case .relic(let id): return isFinal ? 13 : 7 + 2 * RelicGrade.ofRelic(id: id).rawValue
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
        #expect((1...8).map { VillageLayout.houseCount(level: $0) } == [3, 5, 8, 12, 18, 24, 32, 40])
        #expect((1...8).map { VillageLayout.villagerCount(level: $0) } == [4, 6, 8, 10, 12, 14, 16, 18])
        #expect(VillageLayout.houseCount(level: 0) == 3)
        #expect(VillageLayout.houseCount(level: 99) == 40)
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

    // MARK: Not enough room

    /// Scenes as wide as common screens make them, at 2, 3 or 4 points a pixel.
    private static let widths = [427, 480, 540, 576, 640, 720, 853]

    /// Other leaders and more relics make no difference either.
    @Test(arguments: widths)
    func aGrowingVillageNeverLosesHouses(width: Int) {
        for art in [GrowingArt(), GrowingArt(isFinal: true)] {
            var most = 0
            for level in 1...8 {
                var counts: Set<Int> = []
                for leader in Category.allCases {
                    for relics in [0, 2, 20, 30] {
                        counts.insert(town(level, leader, relics, width, art).filter { isHouse($0.kind) }.count)
                    }
                }
                #expect(counts.count == 1, "level \(level): \(counts)")
                #expect(counts.min()! >= most, "level \(level)")
                most = counts.max()!
            }
        }
    }

    @Test(arguments: widths)
    func landmarkAndAllBuildingsAlwaysFit(width: Int) {
        for art in [GrowingArt(), GrowingArt(isFinal: true)] {
            for level in 1...8 {
                for leader in Category.allCases {
                    let items = town(level, leader, 20, width, art)
                    #expect(items.filter { isBuilding($0.kind) }.count == 6)
                    #expect(items.contains { $0.kind == .landmark })
                    #expect(items.allSatisfy { $0.x >= 4 && $0.x + $0.width <= width - 4 })
                    #expect(zip(items, items.dropFirst()).allSatisfy { $0.x + $0.width <= $1.x })
                }
            }
        }
    }

    @Test func commonScreensHaveRoomForHouses() {
        func houses(_ width: Int) -> [Int] {
            (1...8).map { town($0, .art, 20, width, GrowingArt()).filter { isHouse($0.kind) }.count }
        }
        #expect(houses(853) == [3, 5, 8, 12, 18, 24, 32, 35])
        #expect(houses(720) == [3, 5, 8, 12, 18, 24, 25, 25])
        #expect(houses(640) == [3, 5, 8, 12, 18, 18, 18, 18])
        #expect(houses(576) == [3, 5, 8, 12, 14, 14, 14, 14])
        #expect(houses(540) == [3, 5, 8, 11, 11, 11, 11, 11])
        #expect(houses(480) == [3, 5, 6, 6, 6, 6, 6, 6])
    }

    /// On each side of the landmark.
    @Test func treesGoFirstThenRelicsThenHouses() {
        for width in stride(from: 1200, through: 427, by: -7) {
            let items = town(8, .art, 20, width, GrowingArt(isFinal: true))
            let middle = items.first { $0.kind == .landmark }!.x
            for side in [items.filter { $0.x < middle }, items.filter { $0.x > middle }] {
                let trees = side.filter { isTree($0.kind) }.count, relics = side.filter { isRelic($0.kind) }.count
                if relics < 10 { #expect(trees == 0) }
                // Props only occupy frontage left after the residential block.
                if side.filter({ isHouse($0.kind) }).count < 7 { #expect(relics <= 2) }
            }
        }
    }

    /// A relic of a higher grade never makes way for one of a lower grade on the same side.
    @Test func theBestRelicsStay() {
        func grades(_ items: some Sequence<PlacedItem>) -> [RelicGrade] {
            items.compactMap { if case .relic(let id) = $0.kind { RelicGrade.ofRelic(id: id) } else { nil } }
        }
        for width in [427, 480, 540, 576, 640, 720] {
            let kept = grades(town(8, .art, 30, width, GrowingArt())).sorted(by: >)
            #expect(kept == Array(RelicCatalog.all.map(\.grade).sorted(by: >).prefix(kept.count)), "\(width)")
        }
        // Among equals, the one found last.
        let m = Metrics(building: 40, landmark: 48, house: 14, tree: 10, relic: 13)
        let commons = RelicCatalog.all.filter { $0.grade == .common }.map(\.id)
        let kept = compute(level: 8, relics: commons, width: 490, metrics: m).compactMap { i -> String? in
            if case .relic(let id) = i.kind { id } else { nil }
        }
        #expect(!kept.isEmpty && Set(kept) == Set(commons.suffix(kept.count)))
    }

    private func town(_ level: Int, _ leader: Category, _ relics: Int, _ width: Int, _ art: GrowingArt) -> [PlacedItem] {
        // A building can be a level ahead of the village.
        let levels = Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, min(8, level + 1)) })
        return VillageLayout.compute(
            level: level, buildingLevels: levels, leader: leader,
            landmark: LandmarkAppearance(stage: level, base: leader, accents: []),
            relics: RelicCatalog.all.prefix(relics).map(\.id), sceneWidth: width, metrics: art)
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

    @Test func filesGoToTheSamePlaceAsTheirStudy() {
        let items = [PlacedItem(kind: .building(.music, level: 1), x: 10, width: 20),
                     PlacedItem(kind: .landmark, x: 100, width: 50),
                     PlacedItem(kind: .building(.tech, level: 1), x: 200, width: 15)]
        func index(_ c: Category, leader: Category?, _ items: [PlacedItem]) -> Int? {
            VillageLayout.deliveryIndex(for: c, leader: leader, items: items)
        }
        #expect(index(.music, leader: .tech, items) == 0)       // its own building
        #expect(index(.art, leader: .tech, items) == 2)         // none yet: the leader's
        #expect(index(.art, leader: .history, items) == 1)      // the leader has none either: the landmark
        #expect(index(.art, leader: nil, items) == 1)
        #expect(index(.art, leader: .tech, []) == nil)
    }
}
