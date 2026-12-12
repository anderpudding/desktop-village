import Testing
@testable import VillageCore

private func visitingSim(_ phase: VisitPhase = .approaching) -> (TownSim,Int)? {
    var sim = TownSim(villagerCount:8,minX:0,maxX:160,seed:17)
    sim.configureEntrances([.init(id:10,x:40,kind:.home),.init(id:20,x:120,kind:.research)])
    for _ in 0..<2000 {
        _ = sim.step(dt:0.05) { _ in 150 }
        if let v = sim.villagers.first(where:{ $0.visit?.phase==phase }) { return (sim,v.id) }
    }
    return nil
}

@Suite struct ResidentVisitTests {
    @Test func visitsUseTheThresholdAndCompleteWithoutInvisibleCargo() throws {
        var (sim,id) = try #require(visitingSim())
        let doorID = sim.villagers.first { $0.id==id }!.visit!.entranceID
        let x = doorID == 10 ? 40.0 : 120.0
        var phases = Set<VisitPhase>()
        for _ in 0..<700 {
            let v = sim.villagers.first { $0.id==id }!
            if let trip = v.visit {
                phases.insert(trip.phase)
                #expect(v.carrying == nil && v.encounter == nil)
                if [.entering,.inside,.exiting].contains(trip.phase) { #expect(v.x==x && !v.isWalking) }
                if trip.phase == .inside { #expect(!trip.isVisible && !trip.opensDoor) }
            } else if !phases.isEmpty { break }
            _ = sim.step(dt:0.05) { _ in 150 }
        }
        #expect(phases == Set(VisitPhase.allCases))
        let departed = sim.villagers.first { $0.id==id }!
        #expect(departed.visit == nil && abs(departed.x-x)==9)
    }

    @Test func approachAcceptsWorkButInsideResidentsCannotCollectFiles() throws {
        var (sim,id) = try #require(visitingSim())
        let v = sim.villagers.first { $0.id==id }!
        let accepted = sim.dropFile(category:.art,fromX:v.x,fromHeight:0,landingX:v.x)
        #expect(accepted)
        _ = sim.step(dt:0.05) { _ in 150 }
        #expect(sim.villagers.first { $0.id==id }?.visit == nil)
        #expect(sim.villagers.first { $0.id==id }?.carrying == .art)

        var (inside,indoorID) = try #require(visitingSim(.inside))
        let indoor = inside.villagers.first { $0.id==indoorID }!
        _ = inside.dropFile(category:.music,fromX:indoor.x,fromHeight:0,landingX:indoor.x)
        var delivered: [SimEvent] = []
        for _ in 0..<700 {
            delivered += inside.step(dt:0.05) { _ in 150 }
            #expect(inside.villagers.filter { $0.visit != nil }.allSatisfy { $0.carrying == nil })
        }
        #expect(delivered.count == 1 && inside.files.isEmpty)
    }

    @Test func visitsAreSparseReservedAndReproducible() {
        var a = TownSim(villagerCount:4,minX:0,maxX:160,seed:17)
        a.configureEntrances([.init(id:10,x:40,kind:.home),.init(id:20,x:120,kind:.research)])
        var b = a, seen = Set<Int>()
        for _ in 0..<2400 {
            _ = a.step(dt:0.05) { _ in 150 };_ = b.step(dt:0.05) { _ in 150 }
            #expect(a.villagers == b.villagers)
            let visitors = a.villagers.filter { $0.visit != nil }
            #expect(visitors.count<=2)
            #expect(Set(visitors.map { $0.visit!.entranceID }).count == visitors.count)
            seen.formUnion(visitors.map { $0.visit!.entranceID })
        }
        #expect(seen == [10,20])
    }

    @Test func layoutChangesReleaseIndoorResidentsAndSmallTownsStayPopulated() throws {
        var (sim,_) = try #require(visitingSim(.inside))
        sim.configureEntrances([])
        #expect(sim.villagers.allSatisfy { $0.visit == nil })
        (sim,_) = try #require(visitingSim(.inside))
        sim.configure(villagerCount:8,minX:0,maxX:30)
        #expect(sim.villagers.allSatisfy { $0.visit == nil && $0.x<=30 })
        var small = TownSim(villagerCount:2,minX:0,maxX:30,seed:17)
        small.configureEntrances([.init(id:1,x:15,kind:.home)])
        for _ in 0..<800 { _ = small.step(dt:0.1) { _ in 20 } }
        #expect(small.villagers.allSatisfy { $0.visit == nil })
    }
}
