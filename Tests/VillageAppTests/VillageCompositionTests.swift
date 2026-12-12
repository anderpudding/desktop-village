import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct VillageCompositionTests {
    @Test func housesPairWithoutTripleOverlapOrMovingDeliveryAddresses() {
        let art=AtlasArt()
        for width in [427,640,1200] {
            for level in 1...8 {
                for leader in VillageCore.Category.allCases {
                    let appearance=LandmarkAppearance(stage:level,base:leader,accents:[])
                    let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,level) })
                    let frame=VillageFraming.compute(width:width,metrics:art)
                    let original=frame.layout(level:level,buildingLevels:levels,leader:leader,
                                              landmark:appearance,relics:[],metrics:art)
                    let composition=VillageComposition.compute(items:original,width:width,level:level)
                    #expect(composition == VillageComposition.compute(items:original,width:width,level:level))
                    #expect(composition.placements.count==original.count)
                    let architecture=composition.placements.filter { VillageComposition.isBuilding($0.item.kind) }
                    for x in 0..<width {
                        #expect(architecture.filter { x >= $0.item.x && x < $0.item.x+$0.item.width }.count<=2)
                    }
                    #expect(composition.placements.contains( where: { $0.isRear }))
                    for placement in composition.placements {
                        let item=placement.item
                        #expect(item.x>=frame.left && item.x+item.width<=width-frame.right)
                        #expect(item.kind==original[placement.sourceIndex].kind)
                        let partners=architecture.filter { $0.sourceIndex != placement.sourceIndex && VillageComposition.intersects(item,$0.item) }
                        #expect(partners.count<=1, "Each building can belong to only one pair")
                        switch item.kind {
                        case .landmark,.building:
                            #expect(item.x==original[placement.sourceIndex].x)
                            #expect(!placement.isRear)
                        default:break
                        }
                        if placement.isRear {
                            #expect(partners.count==1)
                            if let front=partners.first {
                                let overlap=min(item.x+item.width,front.item.x+front.item.width)-max(item.x,front.item.x)
                                #expect(overlap<=item.width/3)
                                let door=item.x+item.width/2
                                #expect(door<front.item.x || door>=front.item.x+front.item.width)
                            }
                        }
                    }
                }
            }
        }
    }

    @Test func growingVillageFillsTheFrontageWithBuildings() {
        let art=AtlasArt()
        for width in [427,640,1200] {
            var previous=0
            for level in 1...8 {
                let appearance=LandmarkAppearance(stage:level,base:.mystic,accents:[])
                let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,level) })
                let frame=VillageFraming.compute(width:width,metrics:art)
                let items=frame.layout(level:level,buildingLevels:levels,leader:.mystic,
                                       landmark:appearance,relics:[],metrics:art)
                let composition=VillageComposition.compute(items:items,width:width,level:level)
                let architecture=composition.placements.filter { VillageComposition.isBuilding($0.item.kind) }
                let occupied=(0..<width).filter { x in architecture.contains { x >= $0.item.x && x < $0.item.x+$0.item.width } }.count
                #expect(occupied>=previous,"Building coverage must grow with the village")
                if level==8 { #expect(Double(occupied)/Double(frame.townWidth)>=0.90) }
                previous=occupied
                let homes=items.filter { if case .house = $0.kind { true } else { false } }.count
                print("DENSITY width=\(width) street=\(frame.townWidth) forestLeft=\(frame.left) forestRight=\(frame.right) level=\(level) houses=\(homes) occupied=\(occupied)")
            }
        }
    }

    @Test func sculptedSkyIsStableAndWorksAtSmallSizes() {
        for phase in SkyPhase.allCases {
            for (w,h) in [(1,1),(80,60),(640,360)] {
                let first=SkyPainter.draw(phase,width:w,height:h)
                let second=SkyPainter.draw(phase,width:w,height:h)
                #expect(first.width==w && first.height==h)
                #expect(first.dataProvider?.data as Data? == second.dataProvider?.data as Data?)
            }
        }
    }
}
