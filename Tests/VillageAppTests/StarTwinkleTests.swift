import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct StarTwinkleTests {
    @Test func existingNightStarsAreDeterministicSparseAndClearOfTheMoonHalo() {
        for phase in SkyPhase.allCases {
            for (width,height) in [(1,1),(80,50),(640,349),(1200,720)] {
                let parts=SkyPainter.layers(phase,width:width,height:height)
                #expect(parts.stars==SkyPainter.layers(phase,width:width,height:height).stars)
                #expect(parts.stars.count<=64)
                if phase != .night { #expect(parts.stars.isEmpty);continue }
                if width>=640 { #expect(parts.stars.count>10) }
                let base=PixelCanvas(width:width,height:height)
                base.draw(parts.base,x:0,y:0)
                var positions=Set<String>()
                let moonX=width*78/100,moonY=height*74/100,radius=max(13,height/4)+3
                for star in parts.stars {
                    #expect(star.x>=0 && star.x<width && star.y>=0 && star.y<height)
                    #expect((star.x-moonX)*(star.x-moonX)+(star.y-moonY)*(star.y-moonY)>radius*radius)
                    #expect(base.color(star.x,star.y)==star.lit)
                    #expect(star.lit != star.background)
                    positions.insert("\(star.x),\(star.y)")
                }
                #expect(positions.count==parts.stars.count)
            }
        }
    }

    @Test func independentSlowCyclesStayWithinTenPercentAndNeverJumpOrDisappear() {
        let stars=SkyPainter.layers(.night,width:640,height:349).stars
        var sequences=Set<[Int]>()
        for star in stars {
            #expect((18...32).contains(StarTwinkle.period(seed:star.seed)))
            let sequence=(0..<257).map { StarTwinkle.level(time:Double($0)/4,seed:star.seed) }
            sequences.insert(sequence)
            #expect(sequence.min()==0 && sequence.max()==8)
            #expect(zip(sequence,sequence.dropFirst()).allSatisfy { abs($0-$1)<=1 })
        }
        #expect(sequences.count>stars.count/2)
        #expect(StarTwinkle.contrast(level:0)==0.9)
        #expect(StarTwinkle.contrast(level:8)==1)
    }

    @Test func tinyCachedFramesOnlyChangeExistingStarPixels() throws {
        let parts=SkyPainter.layers(.night,width:640,height:349)
        let effect=StarTwinkle(stars:parts.stars)
        let original=PixelCanvas(width:640,height:349)
        original.draw(parts.base,x:0,y:0)
        let positions=Set(parts.stars.map { $0.y*640+$0.x })
        for time in [0.0,7.0,19.0] {
            let rendered=PixelCanvas(width:640,height:349)
            rendered.draw(parts.base,x:0,y:0)
            for sprite in effect.sprites(at:time,ground:0) {
                #expect(sprite.image.width==1 && sprite.image.height==1)
                rendered.draw(sprite.image,x:sprite.x,y:sprite.y)
            }
            var changed=0
            for y in 0..<349 { for x in 0..<640 where original.color(x,y) != rendered.color(x,y) {
                changed+=1
                #expect(positions.contains(y*640+x))
            } }
            #expect(changed>0 && changed<=64)
            for star in parts.stars {
                let color=try #require(rendered.color(star.x,star.y))
                for shift:UInt32 in [0,8,16] {
                    let background=Int((star.background >> shift)&255),lit=Int((star.lit >> shift)&255)
                    let actual=Int((color >> shift)&255)
                    #expect(actual>background && actual<=lit)
                    #expect(lit-actual<=Int(ceil(Double(lit-background)*0.1)))
                }
            }
        }
    }

    @Test func repeatedCyclesReuseImagesWithoutMovingStars() throws {
        let parts=SkyPainter.layers(.night,width:640,height:349)
        let star=try #require(parts.stars.first)
        let effect=StarTwinkle(stars:parts.stars)
        let before=effect.sprites(at:0,ground:11)
        let looped=effect.sprites(at:StarTwinkle.period(seed:star.seed),ground:11)
        #expect(before[0].image === looped[0].image)
        #expect(zip(before,looped).allSatisfy { $0.x==$1.x && $0.y==$1.y })
        #expect(before[0].y==star.y+11)
    }

    @Test func cloudLayerOccludesTwinklingStarsInTheActualAmbientComposition() {
        let background:RGB=0x101630,lit:RGB=0xe0e2e8,cloudColor:RGB=0x324466
        let stars:[StarTwinkle.Star]=[.init(x:5,y:60,seed:34279,background:background,lit:lit),
                                     .init(x:15,y:80,seed:37273,background:background,lit:lit)]
        let base=PixelCanvas(width:20,height:96),cloud=PixelCanvas(width:20,height:96)
        base.rect(0,0,20,96,background)
        for star in stars { base.set(star.x,star.y,lit) }
        cloud.rect(0,58,20,5,cloudColor)
        let art=FixedStarArt(parts:.init(base:base.image(),clouds:[cloud.image()],horizon:nil,stars:stars))
        let scene=AmbientScene(.init(width:20,height:100,groundY:4,sky:.night,items:[],
                                    landmark:.init(stage:1,base:nil,accents:[])),art:art)
        let time=(0..<128).map { Double($0)/4 }.first { StarTwinkle.level(time:$0,seed:stars[1].seed)<=2 }!
        let rendered=PixelCanvas(width:20,height:100)
        for sprite in scene.sprites(at:time) { rendered.draw(sprite.image,x:sprite.x,y:sprite.y) }
        #expect(rendered.color(5,64)==cloudColor)
        #expect(rendered.color(15,84) != lit && rendered.color(15,84) != background)
    }
}

private final class FixedStarArt: ArtProvider {
    let parts:SkyLayers
    private let art=PlaceholderArt()
    init(parts:SkyLayers) { self.parts=parts }
    func image(for kind:PlacedKind,landmark:LandmarkAppearance)->CGImage { art.image(for:kind,landmark:landmark) }
    func width(of kind:PlacedKind,landmark:LandmarkAppearance)->Int { art.width(of:kind,landmark:landmark) }
    func villagerFrames(shirt:Int)->[CGImage] { art.villagerFrames(shirt:shirt) }
    func fileImage(_ c:VillageCore.Category,bundle:Bool)->CGImage { art.fileImage(c,bundle:bundle) }
    func sky(_ p:SkyPhase,size:CGSize)->CGImage { parts.base }
    func skyLayers(_ p:SkyPhase,size:CGSize)->SkyLayers { parts }
}
