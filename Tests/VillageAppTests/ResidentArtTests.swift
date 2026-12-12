import CoreGraphics
import Foundation
import Testing
@testable import VillageCore
@testable import VillageApp

@Suite struct ResidentArtTests {
    @Test func tinyWardrobeHasStableFeetLimitedColorsAndDistinctCuts() {
        let art = ResidentArt()
        var silhouettes = Set<[Bool]>()
        for style in 0..<ResidentArt.styleCount {
            var colors = Set<RGB>()
            for pose in ResidentPose.allCases {
                let image = art.image(style:style,pose:pose)
                #expect(image.width == 7 && image.height == 11)
                #expect(image === art.image(style:style,pose:pose))
                let g = PixelCanvas(width:7,height:11);g.draw(image,x:0,y:0)
                #expect((0..<7).contains { g.color($0,0) != nil })
                if pose.carrying { #expect(g.color(1,10) != nil && g.color(5,10) != nil) }
                if pose.pulling { #expect(g.color(0,4) != nil) }
                var mask: [Bool] = []
                for y in 0..<11 { for x in 0..<7 {
                    let c = g.color(x,y)
                    mask.append(c != nil)
                    if let c { colors.insert(c) }
                } }
                if pose == .idle { silhouettes.insert(mask) }
                // An authored pose is opaque or transparent; antialiasing cannot enter the bank.
                let alpha = image.dataProvider!.data! as Data
                #expect(stride(from:3,to:alpha.count,by:4).allSatisfy { alpha[$0] == 0 || alpha[$0] == 255 })
            }
            #expect(colors.count <= 16)
            #expect(colors.isDisjoint(with:Pal.lights))
        }
        #expect(silhouettes.count >= 8)
        #expect(art.image(style:-1,pose:.idle) === art.image(style:11,pose:.idle))
    }

    @Test func distanceControlsGaitAndReducedMotionSuppressesDecorativeActions() {
        var motion = ResidentMotion()
        func state(_ x:Double,_ walking:Bool = true,_ pastime:VillagerPastime = .pause,
                   cargo: Bool = false,bundle: Bool = false) -> VillagerState {
            VillagerState(id:0,x:x,facing:1,carrying:cargo ? .art : nil,isWalking:walking,
                          carryingBundle:bundle,pastime:pastime,pastimeProgress:0.5,encounter:nil,visit:nil)
        }
        let first = motion.pose(for:state(0),time:0,reducedMotion:false)
        #expect(motion.pose(for:state(0),time:50,reducedMotion:false) == first)
        #expect(motion.pose(for:state(2.5),time:50,reducedMotion:false) == .passing)
        #expect(motion.pose(for:state(5),time:51,reducedMotion:false) == .walkB)
        #expect(motion.pose(for:state(5,false,.read),time:2,reducedMotion:false) == .read)
        #expect(motion.pose(for:state(5,false,.read),time:2,reducedMotion:true) == .idle)
        #expect(motion.pose(for:state(5,false,.read,cargo:true),time:2,reducedMotion:false) == .carryPassing)
        #expect(motion.pose(for:state(5,false,.read,cargo:true,bundle:true),time:2,reducedMotion:false) == .pullPassing)
        #expect(motion.pose(for:state(6),time:2,reducedMotion:true) == .passing)
    }

    @Test func activeProviderAndStudyShareTheNewBodyAndCargoAnchors() {
        let art = AtlasArt()
        #expect(art.residentStyleCount == 12 && art.carriedFileHeight == 11)
        #expect(art.residentImage(style:3,pose:.read).width == 7)
        #expect(PlaceholderArt().carriedFileHeight == 9)
        #if !DV_RELEASE
        let study = ResearchArtStudy(art:art,level:8)
        #expect(study.residentStyleCount == 12 && study.carriedFileHeight == 11)
        #expect(study.residentImage(style:3,pose:.read) === art.residentImage(style:3,pose:.read))
        #endif
    }

    @Test func encounterGesturesTakeTurnsAndRespectReducedMotionAndWork() {
        var motion = ResidentMotion()
        func state(_ elapsed:Double,_ first:Bool = true,_ cargo:Bool = false) -> VillagerState {
            VillagerState(id:1,x:20,facing:1,carrying:cargo ? .art : nil,isWalking:false,
                          carryingBundle:false,pastime:.pause,pastimeProgress:0,
                          encounter:VillagerEncounter(partnerID:2,elapsed:elapsed,duration:3,isInitiator:first),visit:nil)
        }
        #expect(motion.pose(for:state(0),time:99,reducedMotion:false) == .idle)
        #expect(motion.pose(for:state(0.4),time:99,reducedMotion:false) == .greet)
        #expect(motion.pose(for:state(0.4,false),time:99,reducedMotion:false) == .idle)
        #expect(motion.pose(for:state(1,false),time:99,reducedMotion:false) == .nod)
        #expect(motion.pose(for:state(1.6),time:99,reducedMotion:false) == .talk)
        #expect(motion.pose(for:state(2.3,false),time:99,reducedMotion:false) == .talk)
        #expect(motion.pose(for:state(2.3),time:99,reducedMotion:false) == .nod)
        #expect(motion.pose(for:state(2.9),time:99,reducedMotion:false) == .idle)
        #expect(motion.pose(for:state(0.4),time:99,reducedMotion:true) == .idle)
        #expect(motion.pose(for:state(0.4,true,true),time:99,reducedMotion:false) == .carryPassing)
    }
}
