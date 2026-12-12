import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct WoodlandFirefliesTests {
    private func content(width: Int = 640, stage: Int = 8, sky: SkyPhase = .night) -> Backdrop.Content {
        let art=AtlasArt(),frame=VillageFraming.compute(width:width,metrics:art)
        let landmark=LandmarkAppearance(stage:stage,base:.mystic,accents:[])
        let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,stage) })
        return .init(width:width,height:360,groundY:11,sky:sky,
                     items:frame.layout(level:stage,buildingLevels:levels,leader:.mystic,landmark:landmark,relics:[],metrics:art),
                     landmark:landmark,framing:frame)
    }

    @Test func onlyNightWoodlandEdgesHaveASmallDeterministicPopulation() {
        for width in [427,640,1200] {
            for phase in SkyPhase.allCases {
                let c=content(width:width,sky:phase),plan=WoodlandFireflies.plan(c)
                #expect(plan==WoodlandFireflies.plan(c))
                if phase == .night {
                    #expect(!plan.isEmpty && plan.count<=5)
                    #expect(plan.contains { $0.start==0 })
                    #expect(plan.contains { $0.start>0 })
                } else { #expect(plan.isEmpty) }
            }
        }
        var c=content()
        c.items=[]
        #expect(WoodlandFireflies.plan(c).isEmpty)
        c=content();c.framing=nil
        #expect(WoodlandFireflies.plan(c).isEmpty)
        c=content();c.framing = .init(sceneWidth:640,left:5,right:5)
        #expect(WoodlandFireflies.plan(c).isEmpty)
    }

    @Test func entireGlowAndFlightStayLowInsideTheForestAndClearOfTownPlots() {
        for width in [427,640,1200] { for stage in [1,4,8] {
            let c=content(width:width,stage:stage)
            let items=VillageComposition.compute(items:c.items,width:width,level:stage).placements.map(\.item)
            for fly in WoodlandFireflies.plan(c) {
                for tick in 0..<601 {
                    let point=WoodlandFireflies.position(time:Double(tick)/4,firefly:fly)
                    #expect(abs(point.x-fly.x)<=2 && abs(point.y-fly.y)<=1)
                    #expect(point.x-1>=fly.start && point.x+1<fly.end)
                    #expect(point.y-1>c.groundY && point.y+1<=c.groundY+18)
                    #expect(!items.contains { point.x+1 >= $0.x && point.x-1 < $0.x+$0.width })
                    if tick>0 {
                        let previous=WoodlandFireflies.position(time:Double(tick-1)/4,firefly:fly)
                        #expect(abs(point.x-previous.x)<=1 && abs(point.y-previous.y)<=1)
                    }
                }
            }
        } }
    }

    @Test func independentSlowPulsesFadeFullyAwayWithoutAbruptFlashes() {
        let flies=WoodlandFireflies.plan(content())
        var sequences=Set<[Int]>()
        for fly in flies {
            #expect((12...20).contains(WoodlandFireflies.period(seed:fly.seed)))
            let sequence=(0..<257).map { WoodlandFireflies.level(time:Double($0)/4,firefly:fly) }
            sequences.insert(sequence)
            #expect(sequence.min()==0 && sequence.max()==16)
            #expect(sequence.filter { $0==0 }.count>40)
            #expect(zip(sequence,sequence.dropFirst()).allSatisfy { abs($0-$1)<=3 })
        }
        #expect(sequences.count==flies.count)
    }

    @Test func tinyDimGlowFramesAreSharedAndReused() throws {
        let frames=WoodlandFireflies.makeFrames()
        #expect(frames.count==17)
        for (index,image) in frames.enumerated() {
            #expect(image.width==3 && image.height==3)
            let bytes=[UInt8](try #require(image.dataProvider?.data) as Data)
            let alpha=stride(from:3,to:bytes.count,by:4).map { bytes[$0] }
            #expect(alpha[4]<=72)
            #expect(alpha.enumerated().allSatisfy { $0.offset==4 || $0.element<=9 })
            if index==0 { #expect(alpha.allSatisfy { $0==0 }) }
        }
        let effect=WoodlandFireflies(content())
        var images:[CGImage]=[]
        for tick in 0..<129 {
            for sprite in effect.sprites(at:Double(tick)/4) {
                if !images.contains(where:{ $0 === sprite.image }) { images.append(sprite.image) }
            }
        }
        #expect(images.count<=17)
        let c=content()
        #expect(WoodlandFireflies(content(sky:.day)).sprites(at:10).isEmpty)
        #expect(WoodlandFireflies(c).hasMotion)
    }

    @Test func foregroundOccludesFireflyLightInTheActualAmbientComposition() {
        let c=Backdrop.Content(width:100,height:100,groundY:11,sky:.night,
                               items:[.init(kind:.house(variant:0,tall:true),x:0,width:20)],
                               landmark:.init(stage:1,base:nil,accents:[]),
                               framing:.init(sceneWidth:100,left:20,right:20))
        let fly=WoodlandFireflies.plan(c).first!
        let time=(0..<100).map { Double($0)/4 }.first { WoodlandFireflies.level(time:$0,firefly:fly)>=8 }!
        let point=WoodlandFireflies.position(time:time,firefly:fly)
        let scene=AmbientScene(c,art:OccludingFireflyArt())
        let rendered=PixelCanvas(width:100,height:100)
        for sprite in scene.sprites(at:time) { rendered.draw(sprite.image,x:sprite.x,y:sprite.y) }
        let expected=HourLight.of(.night).apply(0x223344)
        for y in (point.y-1)...(point.y+1) { for x in (point.x-1)...(point.x+1) {
            #expect(rendered.color(x,y)==expected)
        } }
    }
}

private final class OccludingFireflyArt: ArtProvider {
    private let art=PlaceholderArt()
    func image(for kind:PlacedKind,landmark:LandmarkAppearance)->CGImage {
        let g=PixelCanvas(width:20,height:24)
        g.rect(0,0,20,24,0x223344)
        return g.image()
    }
    func width(of kind:PlacedKind,landmark:LandmarkAppearance)->Int { 20 }
    func villagerFrames(shirt:Int)->[CGImage] { art.villagerFrames(shirt:shirt) }
    func fileImage(_ c:VillageCore.Category,bundle:Bool)->CGImage { art.fileImage(c,bundle:bundle) }
    func sky(_ p:SkyPhase,size:CGSize)->CGImage { art.sky(p,size:size) }
}
