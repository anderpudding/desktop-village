import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct VillageFramingTests {
    @Test func woodlandMarginsShrinkBeforeEssentialBuildingsOrHomesDisappear() {
        let art=AtlasArt()
        for width in [320,427,640,1200] {
            let frame=VillageFraming.compute(width:width,metrics:art)
            #expect(frame==VillageFraming.compute(width:width,metrics:art))
            #expect(frame.left>=frame.right && frame.right>=0)
            #expect(frame.townWidth+frame.left+frame.right==width)
            #expect(frame.left+frame.right<=width*16/100)
            if width<384 { #expect(frame.left==0 && frame.right==0);continue }
            #expect(frame.left>0 && frame.right>0)
            for stage in 1...8 {
                let appearance=LandmarkAppearance(stage:stage,base:.mystic,accents:[])
                let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,stage) })
                let items=frame.layout(level:stage,buildingLevels:levels,leader:.mystic,
                                       landmark:appearance,relics:[],metrics:art)
                #expect(items.filter { if case .building = $0.kind { true } else { false } }.count==6)
                #expect(items.filter { if case .house = $0.kind { true } else { false } }.count>=2)
                #expect(items.allSatisfy { $0.x>=frame.left && $0.x+$0.width<=width-frame.right })
            }
        }
    }

    @Test func grovesStayOutsideTheStreetAndTreesShareTheFlatGround() {
        let art=AtlasArt()
        for width in [427,640,1200] {
            let frame=VillageFraming.compute(width:width,metrics:art)
            let g=PixelCanvas(width:width,height:100)
            WoodlandGroves.draw(g,framing:frame,ground:11)
            var left=0,right=0
            for y in 0..<100 { for x in 0..<width {
                guard g.color(x,y) != nil else { continue }
                #expect(y>=11)
                #expect(x<frame.left || x>=width-frame.right)
                if x<frame.left { left+=1 } else { right+=1 }
            } }
            #expect(left>0 && right>0)
        }
    }

    @Test func allSixteenHomesAreDistinctAndBothSidesSeeEveryFamily() {
        let art=AtlasArt(),appearance=LandmarkAppearance(stage:8,base:.mystic,accents:[])
        var images=Set<Data>()
        for variant in 0..<VillageLayout.houseVariantCount {
            for tall in [false,true] {
                let image=art.image(for:.house(variant:variant,tall:tall),landmark:appearance)
                #expect(image.width<=32 && image.height<=40)
                if let data=image.dataProvider?.data { images.insert(data as Data) }
            }
        }
        #expect(images.count==16)
        let frame=VillageFraming.compute(width:2200,metrics:art)
        let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,8) })
        let items=frame.layout(level:8,buildingLevels:levels,leader:.mystic,landmark:appearance,relics:[],metrics:art)
        let hall=items.first { $0.kind == .landmark }!
        for left in [true,false] {
            let homes=items.filter { if case .house = $0.kind { return left ? $0.x<hall.x : $0.x>hall.x };return false }
            let families=Set(homes.compactMap { if case .house(let v,_) = $0.kind { v } else { nil } })
            #expect(families.count==8)
            #expect(zip(homes,homes.dropFirst()).allSatisfy { $0.kind != $1.kind })
        }
    }
}
