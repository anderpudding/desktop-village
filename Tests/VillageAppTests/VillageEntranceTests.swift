import AppKit
import Testing
@testable import VillageCore
@testable import VillageApp

@Suite struct VillageEntranceTests {
    private let hall = LandmarkAppearance(stage:8,base:.mystic,accents:[])

    @Test func allCottageDoorsAndStudyArtUseTheirAuthoredArches() throws {
        let art = AtlasArt()
        for variant in 0..<8 { for tall in [false,true] {
            let kind = PlacedKind.house(variant:variant,tall:tall)
            let door = try #require(art.entrance(for:kind,landmark:hall))
            let image=art.image(for:kind,landmark:hall),g=PixelCanvas(width:32,height:40)
            g.draw(image,x:0,y:0)
            #expect(g.color(door.x,3) != nil && g.color(door.x-2,6) != nil)
            #expect(g.color(door.x+1,3) == 0xd8b77b) // authored handle, not the building midpoint
            #expect(door.rounded)
        } }
        for c in Category.allCases { for level in 1...8 {
            let kind = PlacedKind.building(c,level:level)
            let door = try #require(art.entrance(for:kind,landmark:hall))
            let image=art.image(for:kind,landmark:hall),g=PixelCanvas(width:image.width,height:image.height)
            g.draw(image,x:0,y:0)
            #expect(g.color(door.x+1,door.height-4) == 0xd8b77b)
            #expect(door.rounded && door.height==7)
        } }
        #expect(AtlasArt(edition:nil).entrance(for:.house(variant:0,tall:false),landmark:hall) == nil)
        #if !DV_RELEASE
        let study=ResearchArtStudy(art:art,level:3)
        #expect(study.entrance(for:.building(.tech,level:1),landmark:hall)
                == art.entrance(for:.building(.tech,level:3),landmark:hall))
        #endif
    }

    @Test func olderOpenShellsRemainIneligibleAndRoundedDoorsKeepTheirCornersClear() {
        let old=AtlasArt(edition:"skyline")
        #expect(old.entrance(for:.building(.music,level:8),landmark:hall)==nil)
        #expect(old.entrance(for:.building(.mystic,level:8),landmark:hall)==nil)
        #expect(old.entrance(for:.building(.tech,level:8),landmark:hall)?.rounded == false)
        let image=VillageEntrances.openDoor(sky:.day,height:7,rounded:true)
        let g=PixelCanvas(width:5,height:7);g.draw(image,x:0,y:0)
        #expect(g.color(0,6)==nil && g.color(4,6)==nil && g.color(2,6) != nil)
        #expect(g.color(2,0) != nil)
    }

    @Test func coveredRearDoorsAreRejectedAndHouseShiftsAreUsed() {
        let art = AtlasArt()
        let items: [PlacedItem] = [.init(kind:.house(variant:0,tall:true),x:10,width:24),
                                   .init(kind:.building(.history,level:8),x:27,width:38)]
        let content = Backdrop.Content(width:120,height:100,groundY:14,sky:.day,items:items,landmark:hall,framing:nil)
        let composition = VillageComposition.compute(items:items,width:120,level:8)
        let plan = VillageEntrances(content,art:art)
        for door in plan.entries {
            let placement = composition.placements.first { $0.sourceIndex==door.address.id }!
            let local = art.entrance(for:placement.item.kind,landmark:hall)!
            #expect(door.address.x == Double(placement.item.x+local.x))
        }
        let covered = Backdrop.Content(width:120,height:100,groundY:14,sky:.day,
                                      items:[.init(kind:.house(variant:0,tall:false),x:20,width:24),
                                             .init(kind:.building(.history,level:8),x:20,width:38)],landmark:hall,framing:nil)
        #expect(VillageEntrances(covered,art:art).entries.allSatisfy { $0.address.id != 0 })
    }

    @MainActor @Test func liveVisitsAndOpenDoorsMatchTheWallpaperFrame() throws {
        var village = Village.demo(level:8,leader:.mystic);village.placedRelics=[]
        let view = VillageView(logicalSize:CGSize(width:640,height:400),pixelScale:1,art:AtlasArt(),reduceAmbientMotion:{ false },residentSeed:17)
        view.show(village:village,groundInset:4,sky:.night)
        var observed = Set<VisitPhase>()
        for _ in 0..<900 {
            view.tick(dt:0.1)
            let phases = Set(view.residentsInTown.compactMap { $0.visit?.phase })
            guard !phases.isEmpty, !phases.isSubset(of:observed) else { continue }
            observed.formUnion(phases)
            let picture = try #require(view.picture(scale:1)?.render())
            let a=PixelCanvas(width:640,height:400),b=PixelCanvas(width:640,height:400)
            a.draw(picture,x:0,y:0);b.draw(view.snapshot(),x:0,y:0)
            var differences: [String] = []
            for y in 0..<400 { for x in 0..<640 where a.color(x,y) != b.color(x,y) {
                if differences.count<6 { differences.append("\(x),\(y): \(String(describing:a.color(x,y))) / \(String(describing:b.color(x,y)))") }
            } }
            #expect(differences.isEmpty,"Visit phases \(phases): \(differences)")
        }
        #expect(observed == Set(VisitPhase.allCases))
    }
}
