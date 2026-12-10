import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

private func run(_ sim: inout TownSim, seconds: Double, dt: Double = 0.05,
                 buildingX: (Category) -> Double? = { _ in 150 }) -> [SimEvent] {
    var events: [SimEvent] = []
    var t = 0.0
    while t < seconds { events += sim.step(dt: dt, buildingX: buildingX); t += dt }
    return events
}

@Suite struct TownSimTests {
    @Test func villagerFetchesAndDelivers() {
        var sim = TownSim(villagerCount: 3, minX: 0, maxX: 300, seed: 1)
        let ok = sim.dropFile(category: .music, fromX: 100, fromHeight: 60, landingX: 100)
        #expect(ok)
        let events = run(&sim, seconds: 60) { $0 == .music ? 250 : nil }
        #expect(events.count == 1)
        guard case .delivered(let c, let n, let x) = events[0] else { Issue.record("no event"); return }
        #expect(c == .music && n == 1 && abs(x - 250) < 1)
        #expect(sim.files.isEmpty)
    }

    @Test func nearestIdleVillagerClaims() {
        var sim = TownSim(villagerCount: 4, minX: 0, maxX: 1000, seed: 7)
        let target = 500.0
        let nearest = sim.villagers.min { abs($0.x - target) < abs($1.x - target) }!.id
        _ = sim.dropFile(category: .art, fromX: target, fromHeight: 0, landingX: target)
        var carrier: Int?
        for _ in 0..<2000 where carrier == nil {
            _ = sim.step(dt: 0.05) { _ in 900 }
            carrier = sim.villagers.first { $0.carrying != nil }?.id
        }
        #expect(carrier == nearest)
    }

    @Test func capAndBundle() {
        var sim = TownSim(villagerCount: 2, minX: 0, maxX: 300, seed: 2)
        for _ in 0..<20 { let ok = sim.dropFile(category: .tech, fromX: 10, fromHeight: 50, landingX: 20); #expect(ok) }
        let over = sim.dropFile(category: .tech, fromX: 10, fromHeight: 50, landingX: 20)
        #expect(!over)
        sim.dropBundle(category: .trade, count: 30, landingX: 100)
        #expect(sim.files.count == 21)
        let events = run(&sim, seconds: 600)
        let bundle = events.filter { if case .delivered(.trade, 30, _) = $0 { return true }; return false }
        #expect(bundle.count == 1)
        let total = events.reduce(0) { if case .delivered(_, let n, _) = $1 { return $0 + n }; return $0 }
        #expect(total == 50)
        #expect(sim.files.isEmpty)
    }

    @Test func capCountsCarriedFilesAndBundles() {
        var sim = TownSim(villagerCount: 2, minX: 0, maxX: 300, seed: 3)
        sim.dropBundle(category: .art, count: 5, landingX: 50)
        for _ in 0..<19 { let ok = sim.dropFile(category: .art, fromX: 50, fromHeight: 0, landingX: 50); #expect(ok) }
        let over = sim.dropFile(category: .art, fromX: 50, fromHeight: 0, landingX: 50)
        #expect(!over)
        for _ in 0..<5 { sim.dropBundle(category: .art, count: 2, landingX: 60) }   // always accepted
        #expect(sim.files.count == 25)
    }

    @Test func moreFilesJoinAWaitingBundleOfTheSameCategory() {
        var sim = TownSim(villagerCount: 1, minX: 0, maxX: 300, seed: 17)
        let r1 = sim.addToWaitingBundle(category: .art, count: 3)
        #expect(!r1)   // none yet
        sim.dropBundle(category: .art, count: 5, landingX: 50)
        let r2 = sim.addToWaitingBundle(category: .art, count: 3)
        #expect(r2)    // falling
        let r3 = sim.addToWaitingBundle(category: .tech, count: 3)
        #expect(!r3)
        #expect(sim.files.count == 1)
        let events = run(&sim, seconds: 300)
        #expect(events.count == 1)
        if case .delivered(.art, let n, _) = events.first { #expect(n == 8) } else { Issue.record("not delivered") }
    }

    /// The villager pulling it would not notice.
    @Test func filesDoNotJoinABundleOnItsWay() {
        var sim = TownSim(villagerCount: 1, minX: 0, maxX: 300, seed: 18)
        sim.dropBundle(category: .art, count: 5, fromX: 50, fromHeight: 0, landingX: 50)
        for _ in 0..<2000 where !sim.files[0].isCarried { _ = sim.step(dt: 0.05) { _ in 290 } }
        #expect(sim.files[0].isCarried)
        let r4 = sim.addToWaitingBundle(category: .art, count: 3)
        #expect(!r4)
    }

    @Test func aPlainFileIsNotABundle() {
        var sim = TownSim(villagerCount: 0, minX: 0, maxX: 300, seed: 19)
        _ = sim.dropFile(category: .art, fromX: 50, fromHeight: 0, landingX: 50)
        let r5 = sim.addToWaitingBundle(category: .art, count: 3)
        #expect(!r5)
    }

    @Test func extraFilesWaitForFreeVillagers() {
        var sim = TownSim(villagerCount: 1, minX: 0, maxX: 300, seed: 4)
        for _ in 0..<3 { _ = sim.dropFile(category: .mystic, fromX: 100, fromHeight: 0, landingX: 100) }
        _ = sim.step(dt: 0.05) { _ in 200 }
        #expect(sim.files.count == 3)
        #expect(sim.files.filter(\.isCarried).count <= 1)
        let events = run(&sim, seconds: 300) { _ in 200 }
        #expect(events.count == 3)
        #expect(sim.files.isEmpty)
    }

    @Test func landingXIsClamped() {
        var sim = TownSim(villagerCount: 1, minX: 10, maxX: 100, seed: 5)
        _ = sim.dropFile(category: .art, fromX: -500, fromHeight: 40, landingX: 9999)
        _ = sim.dropFile(category: .art, fromX: 0, fromHeight: 40, landingX: -9999)
        for f in sim.files { #expect(f.x >= 10 && f.x <= 100) }
        _ = sim.step(dt: 1) { _ in 50 }
        for f in sim.files { #expect(f.x >= 10 && f.x <= 100) }
    }

    @Test func filesFallWithGravity() {
        var sim = TownSim(villagerCount: 0, minX: 0, maxX: 100, seed: 5)
        _ = sim.dropFile(category: .art, fromX: 50, fromHeight: 120, landingX: 50)
        _ = sim.step(dt: 0.5) { _ in 50 }
        #expect(abs(sim.files[0].height - 60) < 0.001)
        _ = sim.step(dt: 0.1) { _ in 50 }
        _ = sim.step(dt: 0.1) { _ in 50 }
        _ = sim.step(dt: 0.1) { _ in 50 }
        _ = sim.step(dt: 0.1) { _ in 50 }
        _ = sim.step(dt: 0.1) { _ in 50 }
        #expect(sim.files[0].height == 0)
    }

    @Test func nilBuildingDeliversAtCentre() {
        var sim = TownSim(villagerCount: 2, minX: 0, maxX: 200, seed: 6)
        _ = sim.dropFile(category: .art, fromX: 20, fromHeight: 0, landingX: 20)
        let events = run(&sim, seconds: 60) { _ in nil }
        #expect(events == [.delivered(category: .art, count: 1, x: 100)])
    }

    @Test func deterministicForSameSeedAndCalls() {
        func trace() -> [Double] {
            var sim = TownSim(villagerCount: 5, minX: 0, maxX: 400, seed: 99)
            _ = sim.dropFile(category: .art, fromX: 50, fromHeight: 70, landingX: 80)
            _ = sim.dropFile(category: .tech, fromX: 300, fromHeight: 30, landingX: 320)
            var out: [Double] = []
            for _ in 0..<600 {
                _ = sim.step(dt: 1.0 / 30) { _ in 200 }
                out += sim.villagers.map(\.x)
            }
            return out
        }
        #expect(trace() == trace())
    }

    @Test func degenerateConfigurationsAreSafe() {
        var sim = TownSim(villagerCount: -3, minX: 50, maxX: 50, seed: 1)
        #expect(sim.villagers.isEmpty)
        _ = sim.dropFile(category: .art, fromX: 0, fromHeight: 10, landingX: 7)
        _ = run(&sim, seconds: 2)
        #expect(sim.files.count == 1)
        #expect(sim.files[0].x == 50)
        sim.configure(villagerCount: 2, minX: 80, maxX: 20)
        let events = run(&sim, seconds: 30)
        for v in sim.villagers { #expect(v.x.isFinite) }
        for f in sim.files { #expect(f.x.isFinite) }
        #expect(events.count == 1)
        _ = sim.step(dt: 0) { _ in 0 }
        _ = sim.step(dt: -1) { _ in 0 }
    }

    @Test func configureKeepsVillagersAndNeverLosesFiles() {
        var sim = TownSim(villagerCount: 6, minX: 0, maxX: 300, seed: 11)
        for _ in 0..<6 { _ = sim.dropFile(category: .history, fromX: 100, fromHeight: 0, landingX: 100) }
        _ = run(&sim, seconds: 3) { _ in 280 }
        let before = sim.villagers.map(\.id)
        sim.configure(villagerCount: 8, minX: 0, maxX: 300)
        #expect(Array(sim.villagers.map(\.id).prefix(6)) == before)
        #expect(sim.villagers.count == 8)
        sim.configure(villagerCount: 0, minX: 0, maxX: 300)
        #expect(sim.villagers.isEmpty)
        #expect(sim.files.count == 6)
        #expect(sim.files.allSatisfy { !$0.isCarried })
        sim.configure(villagerCount: 2, minX: 0, maxX: 300)
        let events = run(&sim, seconds: 400) { _ in 280 }
        #expect(events.count == 6)
    }

    @Test func shrinkingRangeClampsEverything() {
        var sim = TownSim(villagerCount: 4, minX: 0, maxX: 1000, seed: 12)
        sim.configure(villagerCount: 4, minX: 100, maxX: 200)
        for v in sim.villagers { #expect(v.x >= 100 && v.x <= 200) }
    }

    @Test func deliveredFiresOncePerFile() {
        var sim = TownSim(villagerCount: 3, minX: 0, maxX: 300, seed: 13)
        for c in Category.allCases { _ = sim.dropFile(category: c, fromX: 100, fromHeight: 20, landingX: 150) }
        sim.dropBundle(category: .art, count: 4, landingX: 40)
        let events = run(&sim, seconds: 400) { _ in 120 }
        #expect(events.count == 7)
        #expect(sim.files.isEmpty)
    }
}

@Suite struct ReplayQueueTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func replayQueueAgesOut() {
        var q = ReplayQueue()
        q.push([.art, .music], at: now.addingTimeInterval(-11 * 60))
        q.push([.tech], at: now.addingTimeInterval(-5 * 60))
        #expect(q.drain(now: now) == [[.tech]])
        #expect(q.drain(now: now).isEmpty)
        var q2 = ReplayQueue()
        for i in 0..<51 { q2.push([Category.allCases[i % 6]], at: now) }
        #expect(q2.drain(now: now).flatMap { $0 }.count == 50)
    }

    @Test func exactlyMaxAgeIsKept() {
        var q = ReplayQueue(maxAge: 600, capacity: 50)
        q.push([.art], at: now.addingTimeInterval(-600))
        q.push([.tech], at: now.addingTimeInterval(-600.5))
        #expect(q.drain(now: now) == [[.art]])
    }

    @Test func capacityCountsFilesAcrossPushesOldestFirst() {
        var q = ReplayQueue(maxAge: 600, capacity: 5)
        q.push([.art, .art, .art], at: now.addingTimeInterval(-3))
        q.push([.music, .music, .music], at: now.addingTimeInterval(-2))
        #expect(q.drain(now: now) == [[.art, .art], [.music, .music, .music]])
    }

    @Test func singlePushLargerThanCapacity() {
        var q = ReplayQueue(maxAge: 600, capacity: 3)
        q.push([.art, .music, .tech, .trade, .mystic], at: now)
        #expect(q.drain(now: now) == [[.tech, .trade, .mystic]])
    }

    @Test func drainOrdersOldestFirstWithNoEmptyGroups() {
        var q = ReplayQueue()
        q.push([], at: now)
        q.push([.tech], at: now.addingTimeInterval(-10))
        q.push([.art], at: now.addingTimeInterval(-20))
        #expect(q.drain(now: now) == [[.art], [.tech]])
        #expect(q.drain(now: now) == [])
    }

    @Test func bundleFallsFromWhereItIsDropped() {
        var sim = TownSim(villagerCount: 0, minX: 0, maxX: 300, seed: 14)
        sim.dropBundle(category: .art, count: 4, fromX: 250, fromHeight: 180, landingX: 50)
        #expect(sim.files[0].x == 250 && sim.files[0].height == 180)
        _ = sim.step(dt: 0.75) { _ in nil }   // half way: 90 of 180
        #expect(abs(sim.files[0].height - 90) < 0.001)
        #expect(abs(sim.files[0].x - 150) < 0.001)
        _ = sim.step(dt: 1) { _ in nil }
        #expect(sim.files[0].x == 50 && sim.files[0].height == 0)
        #expect(sim.files[0].isBundle)
    }

    @Test func bundleWithoutAStartFallsStraightDown() {
        var sim = TownSim(villagerCount: 0, minX: 0, maxX: 300, seed: 15)
        sim.dropBundle(category: .art, count: 4, landingX: 50)
        #expect(sim.files[0].x == 50 && sim.files[0].height == 100)
    }

    @Test func carriedFileKnowsWhichWayItsCarrierFaces() {
        for (dest, facing) in [(290.0, 1), (10.0, -1)] {
            var sim = TownSim(villagerCount: 1, minX: 0, maxX: 300, seed: 16)
            sim.dropBundle(category: .art, count: 4, fromX: 150, fromHeight: 0, landingX: 150)
            #expect(sim.files[0].carrierFacing == nil)
            var steps = 0
            while sim.files.first?.isCarried == false, steps < 1000 {
                _ = sim.step(dt: 0.05) { _ in dest }
                steps += 1
            }
            _ = sim.step(dt: 0.1) { _ in dest }   // now walking toward the building
            #expect(sim.files.first?.carrierFacing == facing)
            #expect(sim.villagers[0].facing == facing)
        }
    }
}
