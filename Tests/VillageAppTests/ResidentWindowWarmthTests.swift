import AppKit
import Testing
@testable import VillageCore
@testable import VillageApp

private func roomResident(_ phase:VisitPhase, id:Int=1, room:Int=7) -> VillagerState {
    VillagerState(id:id,x:40,facing:1,carrying:nil,isWalking:phase == .approaching || phase == .leaving,
                  carryingBundle:false,pastime:.pause,pastimeProgress:0,encounter:nil,
                  visit:.init(entranceID:room,phase:phase,elapsed:0))
}

@Suite struct ResidentWindowWarmthTests {
    private let hall=LandmarkAppearance(stage:8,base:.mystic,accents:[])
    private func content(_ sky:SkyPhase = .night) -> Backdrop.Content {
        .init(width:160,height:100,groundY:14,sky:sky,
              items:[.init(kind:.house(variant:0,tall:true),x:20,width:24),
                     .init(kind:.building(.tech,level:8),x:42,width:38),
                     .init(kind:.house(variant:7,tall:true),x:96,width:26)],landmark:hall,framing:nil)
    }

    @Test func onlyCrossingTheThresholdStartsASlowRiseAndExitReturnsToBaseline() {
        var light=ResidentWindowWarmth()
        light.advance(dt:2,residents:[roomResident(.approaching)],reducedMotion:false)
        #expect(light.values.isEmpty)
        var samples:[Double]=[0]
        for _ in 0..<16 {
            light.advance(dt:0.25,residents:[roomResident(.entering)],reducedMotion:false)
            samples.append(light.values[7,default:0])
        }
        #expect(samples.last == 1 && samples[8] == 0.5)
        #expect(zip(samples,samples.dropFirst()).allSatisfy { $1 >= $0 && $1-$0<0.1 })
        light.advance(dt:2,residents:[roomResident(.inside)],reducedMotion:false)
        #expect(light.values[7] == 1)
        var tail:[Double]=[1]
        for _ in 0..<21 {
            light.advance(dt:0.25,residents:[roomResident(.exiting)],reducedMotion:false)
            tail.append(light.values[7,default:0])
        }
        #expect(light.values.isEmpty)
        #expect(zip(tail,tail.dropFirst()).allSatisfy { $1 <= $0 && $0-$1<0.1 })
    }

    @Test func sharedOccupantsFreezeAndReversalsDoNotMultiplyOrJumpTheLight() {
        var a=ResidentWindowWarmth(),b=ResidentWindowWarmth()
        a.advance(dt:2,residents:[roomResident(.inside)],reducedMotion:false)
        b.advance(dt:2,residents:[roomResident(.inside),roomResident(.inside,id:2)],reducedMotion:false)
        #expect(a.values == b.values)
        let frozen=b.values
        b.advance(dt:20,residents:[],reducedMotion:true)
        #expect(b.values == frozen)
        b.advance(dt:.nan,residents:[],reducedMotion:false)
        #expect(b.values == frozen)
        b.advance(dt:0.25,residents:[roomResident(.exiting),roomResident(.inside,id:2)],reducedMotion:false)
        #expect(b.values[7,default:0]>frozen[7,default:0])
        let before=b.values[7,default:0]
        b.advance(dt:0.25,residents:[],reducedMotion:false)
        let turning=b.values[7,default:0]
        #expect(turning<before && before-turning<0.1)
        b.advance(dt:0.25,residents:[roomResident(.inside)],reducedMotion:false)
        #expect(abs(b.values[7,default:0]-turning)<0.1)
    }

    @Test func warmGlassAndSpillStayOnTheirOwnerAndFramesAreReused() throws {
        let art=AtlasArt(),c=content(),front=Backdrop.foreground(c,art:art,includeTrees:false)
        let lights=NightWindowLights(c,art:art,foreground:front)
        let target=try #require(lights.windows.first(where:{ $0.owner==0 }))
        let composition=VillageComposition.compute(items:c.items,width:c.width,level:c.landmark.stage)
        let map=VillageLighting.surfaces(width:front.width,height:front.height,ground:c.groundY,
                                       placements:composition.drawOrder,art:art,landmark:hall,includeTrees:false)
        let before=PixelCanvas(width:front.width,height:front.height),after=PixelCanvas(width:front.width,height:front.height)
        before.draw(front,x:0,y:0);after.draw(front,x:0,y:0)
        for s in lights.sprites(at:7) { before.draw(s.image,x:s.x,y:s.y) }
        let sprites=lights.sprites(at:7,warmth:[target.owner:1])
        for s in sprites { after.draw(s.image,x:s.x,y:s.y) }
        let again=lights.sprites(at:7,warmth:[target.owner:1])
        #expect(sprites.count == again.count && zip(sprites,again).allSatisfy { $0.image === $1.image })
        let glass=Set(lights.windows.filter { $0.owner==0 }.flatMap(\.pixels))
        var changedGlass=0,changedWall=0
        for y in 0..<front.height { for x in 0..<front.width where before.color(x,y) != after.color(x,y) {
            #expect(map.owner[y*front.width+x] == 0)
            if glass.contains(.init(x:x,y:y)) { changedGlass += 1 }
            else { changedWall += 1;#expect(map.response[y*front.width+x]>0) }
        } }
        #expect(changedGlass>0 && changedWall>0)
        for window in lights.windows where window.owner != 0 {
            #expect(window.pixels.allSatisfy { before.color($0.x,$0.y)==after.color($0.x,$0.y) })
        }
    }

    @Test(arguments: ["cottage", "skyline"])
    func steadyWindowsRespondButDaylightAndColoredResearchEmittersStayAsTheyAre(edition: String) throws {
        let art=AtlasArt(edition: edition)
        let framing=VillageFraming.compute(width:1200,metrics:art)
        let levels=Dictionary(uniqueKeysWithValues:Category.allCases.map { ($0,8) })
        let c=Backdrop.Content(width:1200,height:300,groundY:14,sky:.night,
                               items:framing.layout(level:8,buildingLevels:levels,leader:.mystic,landmark:hall,relics:[],metrics:art),landmark:hall,framing:framing)
        let front=Backdrop.foreground(c,art:art,includeTrees:false),lights=NightWindowLights(c,art:art,foreground:front)
        let steady=try #require(lights.windows.first(where:{ !$0.isAnimated }))
        let g=PixelCanvas(width:front.width,height:front.height),base=PixelCanvas(width:front.width,height:front.height)
        g.draw(front,x:0,y:0);base.draw(front,x:0,y:0)
        for s in lights.sprites(at:0,warmth:[steady.owner:1]) { g.draw(s.image,x:s.x,y:s.y) }
        #expect(steady.pixels.contains { g.color($0.x,$0.y) != base.color($0.x,$0.y) })
        for y in 0..<front.height { for x in 0..<front.width {
            if let color=base.color(x,y),Pal.lights.contains(color),color != Pal.lamp { #expect(g.color(x,y)==color) }
        } }
        for sky in [SkyPhase.day,.dawn,.sunset] {
            let c=content(sky),f=Backdrop.foreground(c,art:art,includeTrees:false)
            #expect(NightWindowLights(c,art:art,foreground:f).sprites(at:9,warmth:[0:1,1:1]).isEmpty)
        }
    }

    @MainActor @Test func realVisitsDriveWarmthAndReducedMotionFreezesTheResponse() {
        var reduced=false,village=Village.demo(level:8,leader:.mystic);village.placedRelics=[]
        let view=VillageView(logicalSize:CGSize(width:640,height:400),pixelScale:1,art:AtlasArt(),
                             reduceAmbientMotion:{ reduced },residentSeed:17)
        view.show(village:village,groundInset:4,sky:.night)
        var rise=false,decay=false,prior:[Int:Double]=[:]
        for _ in 0..<1000 {
            view.tick(dt:0.1)
            let values=view.residentWindowWarmth
            if values.values.contains(where:{ $0>0 && $0<1 }) { rise=true }
            for (owner,value) in values where value<prior[owner,default:0] { decay=true }
            prior=values
        }
        #expect(rise && decay && !prior.isEmpty)
        reduced=true
        for _ in 0..<100 { view.tick(dt:0.1) }
        #expect(view.residentWindowWarmth == prior)
        view.show(village:village,groundInset:4,sky:.day)
        #expect(view.residentWindowWarmth.isEmpty)
    }
}
