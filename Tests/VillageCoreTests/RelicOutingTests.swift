import Foundation
import Testing
@testable import VillageCore

private let home = UUID(), elsewhere = UUID()
private let doors: [TownEntrance] = [.init(id: 10, x: 40, kind: .home), .init(id: 20, x: 120, kind: .research)]

private func town(_ relics: [String], doors: [TownEntrance] = doors, seed: UInt64 = 17) -> TownSim {
    var sim = TownSim(villagerCount: 8, minX: 0, maxX: 160, seed: seed)
    sim.configureEntrances(doors)
    sim.configureRelics(relics, village: home)
    return sim
}

private extension TownSim {
    var carrier: VillagerState? { villagers.first { $0.relic != nil } }

    /// False when it did not happen in time.
    mutating func run(atMost seconds: Double, until done: (TownSim) -> Bool) -> Bool {
        for _ in 0..<Int(seconds / 0.05) {
            if done(self) { return true }
            _ = step(dt: 0.05) { _ in 150 }
        }
        return done(self)
    }
}

private func townWithCarrier(_ relics: [String] = ["a", "b"]) throws -> (TownSim, VillagerState) {
    var sim = town(relics)
    try #require(sim.run(atMost: 300) { $0.carrier != nil })
    return (sim, sim.carrier!)
}

@Suite struct RelicRotationTests {
    private func drawn(_ count: Int, from rotation: inout RelicRotation, _ rng: inout SeededRNG) -> [String] {
        (0..<count).compactMap { _ in rotation.next(using: &rng) }
    }

    @Test func everyRelicComesOnceARound() {
        var rng = SeededRNG(seed: 1), rotation = RelicRotation()
        #expect(rotation.isEmpty)
        #expect(drawn(1, from: &rotation, &rng) == [])
        _ = rotation.follow(["a", "b", "c"], village: home)
        for _ in 0..<5 { #expect(drawn(3, from: &rotation, &rng).sorted() == ["a", "b", "c"]) }
    }

    @Test func aNewRelicGoesFirst() {
        var rng = SeededRNG(seed: 1), rotation = RelicRotation()
        _ = rotation.follow(["a", "b"], village: home)
        #expect(!rotation.hasFresh)
        let changed = rotation.follow(["a", "b", "c"], village: home)
        #expect(!changed)
        #expect(rotation.hasFresh)
        #expect(drawn(1, from: &rotation, &rng) == ["c"])
        #expect(!rotation.hasFresh)
    }

    @Test func anotherVillageStartsOver() {
        var rng = SeededRNG(seed: 1), rotation = RelicRotation()
        _ = rotation.follow(["a", "b"], village: home)
        let changed = rotation.follow(["x", "y"], village: elsewhere)
        #expect(changed)
        #expect(!rotation.hasFresh)
        #expect(drawn(4, from: &rotation, &rng).sorted() == ["x", "x", "y", "y"])
    }

    @Test func anInterruptedNewRelicComesBack() {
        var rng = SeededRNG(seed: 1), rotation = RelicRotation()
        _ = rotation.follow(["a"], village: home)
        _ = rotation.follow(["a", "c"], village: home)
        #expect(drawn(1, from: &rotation, &rng) == ["c"])
        rotation.putBack("c")
        #expect(rotation.hasFresh)
        #expect(drawn(1, from: &rotation, &rng) == ["c"])
    }
}

@Suite struct RelicOutingTests {
    @Test func outingsAreSingleSpacedAndAlwaysEnd() {
        var sim = town(["a", "b", "c"])
        var started: Double?, ended: Double?, carrier: Int?, count = 0
        for i in 0..<36_000 {
            let now = Double(i) * 0.05
            let carriers = sim.villagers.filter { $0.relic != nil }
            #expect(carriers.count <= 1)
            if let c = carriers.first, started == nil {
                #expect(now >= (ended.map { $0 + 180 } ?? 60) - 0.1)
                started = now; carrier = c.id; count += 1
            } else if carriers.isEmpty, let s = started {
                #expect(now - s <= 90)
                #expect(sim.villagers.first { $0.id == carrier }?.visit?.phase == .entering)
                started = nil; ended = now
            }
            _ = sim.step(dt: 0.05) { _ in 150 }
        }
        #expect(count >= 4)
    }

    @Test func theRelicIsNeverInADoorway() {
        var sim = town(["a", "b"])
        for _ in 0..<12_000 {
            for v in sim.villagers where v.relic != nil {
                #expect(v.visit == nil || v.visit?.phase == .leaving || v.visit?.phase == .approaching)
            }
            _ = sim.step(dt: 0.05) { _ in 150 }
        }
    }

    @Test func noRelicsOrNoDoorsMeansNoOuting() {
        for var sim in [town([]), town(["a"], doors: [])] {
            let happened = sim.run(atMost: 600) { $0.carrier != nil }
            #expect(!happened)
        }
    }

    @Test func aFreshRelicDoesNotWait() throws {
        var (sim, carrier) = try townWithCarrier()
        sim.configureRelics(["a", "b", "new"], village: home)
        #expect(sim.carrier?.relic == carrier.relic)
        try #require(sim.run(atMost: 100) { $0.carrier == nil })
        try #require(sim.run(atMost: 120) { $0.carrier != nil })
        #expect(sim.carrier?.relic == "new")
    }

    @Test func switchingVillagesEndsTheOuting() throws {
        var (sim, _) = try townWithCarrier()
        sim.configureRelics(["x"], village: elsewhere)
        #expect(sim.carrier == nil)
        try #require(sim.run(atMost: 500) { $0.carrier != nil })
        #expect(sim.carrier?.relic == "x")
    }

    @Test func aCarrierLeavesFilesToOthers() throws {
        var (sim, carrier) = try townWithCarrier()
        let dropped = sim.dropFile(category: .art, fromX: carrier.x, fromHeight: 0, landingX: carrier.x)
        #expect(dropped)
        let delivered = sim.run(atMost: 60) { town in
            #expect(town.carrier?.carrying == nil)
            return town.files.isEmpty
        }
        #expect(delivered)
    }

    @Test func resizingEndsTheOuting() throws {
        var (sim, _) = try townWithCarrier()
        sim.configure(villagerCount: 8, minX: 0, maxX: 100)
        #expect(sim.carrier == nil)
    }

    @Test func aCarrierWaitsForAFreeDoor() {
        var sim = town(["a", "b"], doors: [doors[0]])
        var last: VillagerState?, outings = 0
        for _ in 0..<12_000 {
            let now = sim.carrier
            if let last, now == nil { #expect(sim.villagers.first { $0.id == last.id }?.visit?.phase == .entering) }
            if let last, let now { #expect(now.id == last.id && now.relic == last.relic) }
            if last == nil, now != nil { outings += 1 }
            last = now
            _ = sim.step(dt: 0.05) { _ in 150 }
        }
        #expect(outings >= 1)
    }

    @Test func outingsAreReproducible() {
        var a = town(["a", "b", "c"]), b = town(["a", "b", "c"])
        for _ in 0..<6000 {
            _ = a.step(dt: 0.05) { _ in 150 }; _ = b.step(dt: 0.05) { _ in 150 }
            #expect(a.villagers == b.villagers)
        }
    }
}
