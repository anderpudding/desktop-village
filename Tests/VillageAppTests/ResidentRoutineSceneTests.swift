import AppKit
import Testing
@testable import VillageCore
@testable import VillageApp

@Suite struct ResidentRoutineSceneTests {
    @MainActor @Test func resolvedSkyChangesHabitsWithoutInterruptingAnIndoorResident() {
        var village=Village.demo(level:8,leader:.mystic);village.placedRelics=[]
        let view=VillageView(logicalSize:CGSize(width:640,height:400),pixelScale:1,art:AtlasArt(),
                             reduceAmbientMotion:{ true },residentSeed:17)
        view.show(village:village,groundInset:4,sky:.night)
        #expect(view.residentRoutinePhase == .night)
        for _ in 0..<500 {
            view.tick(dt:0.1)
            if view.residentsInTown.contains(where:{ $0.visit?.phase == .inside }) { break }
        }
        let before=view.residentsInTown
        #expect(before.contains { $0.visit?.phase == .inside })
        view.show(village:village,groundInset:4,sky:.day)
        #expect(view.residentRoutinePhase == .day)
        #expect(view.residentsInTown == before)
        view.show(village:village,groundInset:4,sky:.sunset)
        #expect(view.residentRoutinePhase == .sunset && view.residentsInTown == before)
        view.show(village:village,groundInset:4,sky:.dawn)
        #expect(view.residentRoutinePhase == .dawn && view.residentsInTown == before)
    }
}
