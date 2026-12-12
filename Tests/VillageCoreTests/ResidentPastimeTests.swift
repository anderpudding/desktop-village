import Testing
@testable import VillageCore

@Suite struct ResidentPastimeTests {
    @Test func quietActivitiesAreSeededAndAllRemainAvailableForWork() {
        var a = TownSim(villagerCount:12,minX:0,maxX:300,seed:17)
        var b = a
        var seen = Set<Int>()
        for _ in 0..<1200 {
            _ = a.step(dt:0.05) { _ in 300 }
            _ = b.step(dt:0.05) { _ in 300 }
            #expect(a.villagers == b.villagers)
            for v in a.villagers where !v.isWalking { seen.insert(v.pastime.rawValue) }
        }
        #expect(seen.count == VillagerPastime.allCases.count)
        #expect(a.villagers.allSatisfy { (0...1).contains($0.pastimeProgress) })
    }

    @Test func readingIsInterruptedImmediatelyAndCargoReportsItsOwnType() {
        var sim = TownSim(villagerCount:3,minX:0,maxX:300,seed:9)
        // ID 2 begins with a book; drop work at that resident's feet.
        let reader = sim.villagers[2]
        #expect(reader.pastime == .read)
        let accepted = sim.dropFile(category:.art,fromX:reader.x,fromHeight:0,landingX:reader.x)
        #expect(accepted)
        _ = sim.step(dt:0.05) { _ in 300 }
        let carrier = sim.villagers.first { $0.carrying != nil }!
        #expect(carrier.id == reader.id)
        #expect(carrier.pastime == .pause && !carrier.carryingBundle)
        #expect(carrier.pastimeProgress == 0)

        var bundle = TownSim(villagerCount:1,minX:0,maxX:300,seed:9)
        let x = bundle.villagers[0].x
        bundle.dropBundle(category:.trade,count:7,fromX:x,fromHeight:0,landingX:x)
        _ = bundle.step(dt:0.05) { _ in 300 }
        #expect(bundle.villagers[0].carryingBundle)
    }
}
