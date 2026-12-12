import Testing
@testable import VillageCore

private let routineDoors: [TownEntrance] = (0..<6).map {
    .init(id:$0,x:Double(30+$0*60),kind:$0%2 == 0 ? .home : .research)
}

private func routineTown(_ sky:SkyPhase, population:Int = 18, seed:UInt64 = 17) -> TownSim {
    var sim=TownSim(villagerCount:population,minX:0,maxX:360,seed:seed)
    sim.configureEntrances(routineDoors);sim.configureRoutine(sky:sky);return sim
}

private struct RoutineObservation {
    var homes=0, labs=0, homeTime=0.0, labTime=0.0, minimumOutside=Int.max
}

private func observeRoutine(_ sky:SkyPhase, population:Int = 18, seed:UInt64, seconds:Int) -> RoutineObservation {
    var sim=routineTown(sky,population:population,seed:seed),result=RoutineObservation(),previous=Set<Int>()
    for _ in 0..<(seconds*10) {
        _ = sim.step(dt:0.1) { _ in 330 }
        let visitors=sim.villagers.filter { $0.visit != nil }
        result.minimumOutside=min(result.minimumOutside,population-visitors.count)
        for v in visitors {
            let trip=v.visit!,home=routineDoors.first { $0.id==trip.entranceID }!.kind == .home
            if !previous.contains(v.id) { if home { result.homes += 1 } else { result.labs += 1 } }
            if trip.phase == .inside { if home { result.homeTime += 0.1 } else { result.labTime += 0.1 } }
        }
        previous=Set(visitors.map(\.id))
    }
    return result
}

@Suite struct ResidentRoutineTests {
    @Test func daysFavorResearchAndNightsHaveMoreResidentsAtHome() {
        for seed:UInt64 in [7,17,51] {
            let day=observeRoutine(.day,seed:seed,seconds:600)
            let night=observeRoutine(.night,seed:seed,seconds:600)
            #expect(day.labs>day.homes && day.labTime>day.homeTime)
            #expect(night.homes>night.labs && night.homeTime>night.labTime)
            #expect(night.homeTime>day.homeTime*2)
            #expect(day.homes>0 && night.labs>0) // errands and late work still happen
        }
    }

    @Test func everyPhaseLeavesThreeQuartersOfTheTownOutside() {
        for phase in SkyPhase.allCases { for population in [4,8,18] {
            let result=observeRoutine(phase,population:population,seed:17,seconds:180)
            #expect(result.minimumOutside>=max(2,(population*3+3)/4))
        } }
    }

    @Test func phaseChangesPreserveCurrentVisitsAndRepeatedRefreshDoesNotRestartTheRoutine() throws {
        var sim=routineTown(.night)
        for _ in 0..<500 {
            _ = sim.step(dt:0.1) { _ in 330 }
            if sim.villagers.contains(where:{ $0.visit?.phase == .inside }) { break }
        }
        let before=sim.villagers
        #expect(before.contains { $0.visit?.phase == .inside })
        sim.configureRoutine(sky:.day)
        #expect(sim.routinePhase == .day && sim.villagers == before)
        let id=try #require(before.first { $0.visit?.phase == .inside }?.id)
        var clone=sim
        var finishedOriginalHold=false
        for _ in 0..<1500 {
            sim.configureRoutine(sky:.day)
            _ = sim.step(dt:0.1) { _ in 330 };_ = clone.step(dt:0.1) { _ in 330 }
            #expect(sim.villagers == clone.villagers)
            if sim.villagers.first(where:{ $0.id==id })?.visit?.phase != .inside { finishedOriginalHold=true }
        }
        #expect(finishedOriginalHold)
    }

    @Test func nightOccupancyStillLeavesCouriersForABurstOfWork() {
        var sim=routineTown(.night,population:8)
        for _ in 0..<500 { _ = sim.step(dt:0.1) { _ in 330 } }
        for i in 0..<20 { _ = sim.dropFile(category:.art,fromX:Double(i*17),fromHeight:0,landingX:Double(i*17)) }
        var events: [SimEvent] = []
        for _ in 0..<1800 {
            events += sim.step(dt:0.1) { _ in 330 }
            #expect(sim.villagers.filter { $0.visit != nil }.allSatisfy { $0.carrying == nil })
        }
        #expect(events.count == 20 && sim.files.isEmpty)
    }
}
