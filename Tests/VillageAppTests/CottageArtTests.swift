import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct CottageArtTests {
    private let hall=LandmarkAppearance(stage:8,base:.mystic,accents:[])
    @Test func fieldsShareClayAndPlasterAndDoNotUseCategoricalEmissiveColors() {
        let art=AtlasArt()
        let roof:Set<RGB>=[0x8f4e3d,0xba714e,0xd79a67]
        let forbidden=Set<RGB>([Pal.magic,Pal.tealLight]+Pal.glass)
        var silhouettes=Set<[Bool]>()
        for category in VillageCore.Category.allCases { for level in 1...8 {
            let image=art.image(for:.building(category,level:level),landmark:hall)
            let g=PixelCanvas(width:image.width,height:image.height);g.draw(image,x:0,y:0)
            var colors=Set<RGB>()
            for y in 0..<image.height { for x in 0..<image.width {
                if let c=g.color(x,y) { colors.insert(c) }
            } }
            #expect(colors.count<=32 && roof.isSubset(of:colors))
            #expect(colors.contains(0xead0a4) && colors.contains(Pal.lamp))
            #expect(colors.isDisjoint(with:forbidden))
            if level==8 {
                var mask=[Bool](repeating:false,count:48*64)
                for y in 0..<image.height { for x in 0..<image.width { mask[y*48+x]=g.color(x,y) != nil } }
                silhouettes.insert(mask)
            }
        } }
        #expect(silhouettes.count==6)
    }

    @Test func defaultEditionChangesTheArchitectureAndAllHomesKeepTheSameDoorScale() throws {
        let art=AtlasArt(),old=AtlasArt(edition:"skyline")
        for category in VillageCore.Category.allCases {
            let kind=PlacedKind.building(category,level:8)
            #expect(art.image(for:kind,landmark:hall).dataProvider?.data as Data?
                    != old.image(for:kind,landmark:hall).dataProvider?.data as Data?)
        }
        for v in 0..<8 { for tall in [false,true] {
            let kind=PlacedKind.house(variant:v,tall:tall)
            let door=try #require(art.entrance(for:kind,landmark:hall))
            #expect(door.height==7 && door.rounded)
            let image=art.image(for:kind,landmark:hall)
            #expect(image.width<=32 && image.height<=40)
        } }
        for c:RGB in [0x8f4e3d,0xba714e,0xd79a67] { #expect(VillageLighting.response(c)==0.28) }
    }
}
