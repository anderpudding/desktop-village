import Testing
@testable import VillageCore

private func encounterSim() -> TownSim? {
    var sim = TownSim(villagerCount:8,minX:0,maxX:160,seed:17)
    for _ in 0..<2400 {
        _ = sim.step(dt:0.05) { _ in 150 }
        if sim.villagers.contains(where:{ $0.encounter != nil }) { return sim }
    }
    return nil
}

@Suite struct ResidentEncounterTests {
    @Test func aReciprocalPairStopsWithoutMovingAndThenResumes() throws {
        var sim = try #require(encounterSim())
        let pair = sim.villagers.filter { $0.encounter != nil }
        #expect(pair.count == 2)
        let a=pair[0],b=pair[1]
        #expect(a.encounter?.partnerID == b.id && b.encounter?.partnerID == a.id)
        #expect(a.encounter?.isInitiator != b.encounter?.isInitiator)
        #expect((9...12).contains(abs(a.x-b.x)))
        #expect(a.facing == (a.x<b.x ? 1 : -1) && b.facing == -a.facing)
        for _ in 0..<20 {
            _ = sim.step(dt:0.05) { _ in 150 }
            for original in pair {
                let current = sim.villagers.first { $0.id==original.id }!
                #expect(current.x == original.x && !current.isWalking)
                #expect(current.encounter != nil && current.carrying == nil)
            }
        }
        for _ in 0..<60 { _ = sim.step(dt:0.05) { _ in 150 } }
        #expect(sim.villagers.filter { [a.id,b.id].contains($0.id) }.allSatisfy { $0.encounter == nil })
        #expect(sim.villagers.contains { $0.id==a.id && $0.x != a.x })
        #expect(sim.villagers.contains { $0.id==b.id && $0.x != b.x })
    }

    @Test func workImmediatelyReleasesBothPartnersAndStillDelivers() throws {
        var sim = try #require(encounterSim())
        let pair = sim.villagers.filter { $0.encounter != nil }
        let worker = pair[0]
        let accepted = sim.dropFile(category:.music,fromX:worker.x,fromHeight:0,landingX:worker.x)
        #expect(accepted)
        var events = sim.step(dt:0.05) { _ in 150 }
        #expect(sim.villagers.allSatisfy { $0.encounter == nil })
        #expect(sim.villagers.first { $0.id==worker.id }?.carrying == .music)
        for _ in 0..<500 { events += sim.step(dt:0.05) { _ in 150 } }
        #expect(events.count == 1 && sim.files.isEmpty)
    }

    @Test func cooldownsPreventRepeatStopsAndOnlyOnePairCanTalk() throws {
        var a = try #require(encounterSim())
        var b = a
        let original = Set(a.villagers.filter { $0.encounter != nil }.map(\.id))
        for step in 0..<1200 {
            _ = a.step(dt:0.05) { _ in 150 }; _ = b.step(dt:0.05) { _ in 150 }
            #expect(a.villagers == b.villagers)
            let pair = a.villagers.filter { $0.encounter != nil }
            #expect(pair.count == 0 || pair.count == 2)
            if (80..<420).contains(step) { #expect(pair.allSatisfy { !original.contains($0.id) }) }
            for v in pair { #expect(pair.contains { $0.id == v.encounter?.partnerID }) }
        }
    }

    @Test func resizingOrRemovingResidentsCannotLeaveAnOrphanedConversation() throws {
        var sim = try #require(encounterSim())
        let count = sim.villagers.count
        sim.configure(villagerCount:count,minX:4,maxX:4)
        #expect(sim.villagers.allSatisfy { $0.encounter == nil && $0.x==4 })
        for _ in 0..<200 { _ = sim.step(dt:0.05) { _ in 4 } }
        #expect(sim.villagers.allSatisfy { $0.encounter == nil })
        sim = try #require(encounterSim())
        sim.configure(villagerCount:0,minX:0,maxX:160)
        sim.configure(villagerCount:2,minX:0,maxX:160)
        #expect(sim.villagers.allSatisfy { $0.encounter == nil })
    }
}
