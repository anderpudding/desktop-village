import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct VillageLightingTests {
    private let landmark=LandmarkAppearance(stage:1,base:nil,accents:[])

    private func fixture(sky: SkyPhase = .night, overlap: Bool = false) -> (PixelCanvas,Backdrop.Content,[VillageComposition.Placement],FixtureSurfaceArt) {
        let art=FixtureSurfaceArt()
        var placements=[VillageComposition.Placement(item:.init(kind:.house(variant:0,tall:false),x:2,width:14),sourceIndex:0,isRear:overlap)]
        if overlap { placements.append(.init(item:.init(kind:.house(variant:1,tall:false),x:11,width:14),sourceIndex:1)) }
        let source=PixelCanvas(width:40,height:40)
        source.rect(0,0,40,11,0x60744b)
        for p in placements { source.draw(art.image(for:p.item.kind,landmark:landmark),x:p.item.x,y:11) }
        let content=Backdrop.Content(width:40,height:100,groundY:11,sky:sky,items:placements.map(\.item),landmark:landmark)
        return (source,content,placements,art)
    }

    @Test func oneWindowIsOneSoftAreaAndCoresStayIntact() {
        let (source,c,placements,art)=fixture()
        let map=VillageLighting.surfaces(width:40,height:40,ground:11,placements:placements,art:art,landmark:landmark,includeTrees:false)
        let emitters=VillageLighting.emitters(source,surfaces:map)
        #expect(emitters.count==1 && emitters[0].pixels==16)
        let image=VillageLighting.render(source,content:c,placements:placements,art:art,includeTrees:false)
        let result=PixelCanvas(width:image.width,height:image.height)
        result.draw(image,x:0,y:0)
        #expect(result.color(8,17)==Pal.lamp)
        let base=HourLight.of(.night).apply(0xd4b38c)
        let near=result.color(6,17)!,far=result.color(3,17)!
        #expect(((near >> 16)&255)>((far >> 16)&255))
        #expect(((far >> 16)&255)>((base >> 16)&255))
        let ratio=Double(Int((near >> 16)&255)-Int((base >> 16)&255))/Double(255-Int((base >> 16)&255))
        #expect(ratio>0.10 && ratio<=0.24)
        #expect(VillageLighting.response(0x4c3740)<VillageLighting.response(0xd4b38c))
    }

    @Test func rearWindowDoesNotLightTheNearerWall() {
        let (source,c,placements,art)=fixture(overlap:true)
        let image=VillageLighting.render(source,content:c,placements:placements,art:art,includeTrees:false)
        let result=PixelCanvas(width:image.width,height:image.height)
        result.draw(image,x:0,y:0)
        // Rear opening ends at scene x=10; x=11 is the nearer unlit house.
        #expect(result.color(11,17)==HourLight.of(.night).apply(0xd4b38c))
        #expect(result.color(6,17) != HourLight.of(.night).apply(0xd4b38c))
    }

    @Test func daylightKeepsTheExistingHourTransformAndAirRemainsTransparent() {
        let (source,c,placements,art)=fixture(sky:.day)
        let expected=HourLight.of(.day)
        let image=VillageLighting.render(source,content:c,placements:placements,art:art,includeTrees:false)
        let result=PixelCanvas(width:image.width,height:image.height)
        result.draw(image,x:0,y:0)
        for y in 0..<40 { for x in 0..<40 {
            if let color=source.color(x,y) { #expect(result.color(x,y)==expected.apply(color)) }
            else { #expect(result.color(x,y)==nil) }
        } }
    }

    @Test func reflectionIsLocalAndKeepsGroundAndDistantAirQuiet() throws {
        let (source,c,placements,art)=fixture()
        let image=VillageLighting.render(source,content:c,placements:placements,art:art,includeTrees:false)
        let result=PixelCanvas(width:image.width,height:image.height)
        result.draw(image,x:0,y:0)
        for x in 0..<40 {
            #expect(result.color(x,0)==HourLight.of(.night).apply(0x60744b))
            #expect(result.color(x,35)==nil)
        }
        #expect(result.color(30,17)==nil)
        // No distant surface receives a window's reflection, and no broad halo fills the empty sky.
        let bytes=[UInt8](try #require(image.dataProvider?.data) as Data)
        for row in 0..<image.height {
            let y=image.height-1-row
            if y>=30 {
                for x in 0..<image.width { #expect(bytes[row*image.bytesPerRow+x*4+3]==0) }
            }
        }
    }
}

private final class FixtureSurfaceArt: ArtProvider {
    private let fallback=PlaceholderArt()
    func image(for kind:PlacedKind,landmark:LandmarkAppearance)->CGImage {
        let g=PixelCanvas(width:14,height:14)
        g.rect(0,0,14,14,0xd4b38c)
        if case .house(variant:0,_) = kind { g.rect(5,5,4,4,Pal.lamp) }
        return g.image()
    }
    func width(of kind:PlacedKind,landmark:LandmarkAppearance)->Int { 14 }
    func sky(_ p:SkyPhase,size:CGSize)->CGImage { fallback.sky(p,size:size) }
    func villagerFrames(shirt:Int)->[CGImage] { fallback.villagerFrames(shirt:shirt) }
    func fileImage(_ c:VillageCore.Category,bundle:Bool)->CGImage { fallback.fileImage(c,bundle:bundle) }
}
