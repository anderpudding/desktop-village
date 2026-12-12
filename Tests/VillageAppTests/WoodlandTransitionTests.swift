import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct WoodlandTransitionTests {
    @Test func speciesHaveDifferentSilhouettesAtTheSameScale() {
        var silhouettes=Set<Data>()
        for species in WoodlandGroves.Species.allCases {
            let g=PixelCanvas(width:48,height:56)
            let tree=WoodlandGroves.Tree(species:species,x:24,height:40,radius:10,far:false,seed:43,start:0,end:48)
            WoodlandGroves.drawTree(g,tree:tree,ground:3)
            var mask=[UInt8]()
            for y in 0..<56 { for x in 0..<48 { mask.append(g.color(x,y)==nil ? 0 : 1) } }
            silhouettes.insert(Data(mask))
            #expect(g.color(24,3) != nil,"Every trunk stands on the same ground")
            for x in 0..<48 { #expect(g.color(x,44)==nil,"Trees must stay below their fixed sky budget") }
        }
        #expect(silhouettes.count==5)
    }

    @Test func woodlandStepsDownTowardTownAndUsesEverySpecies() {
        let art=AtlasArt()
        for width in [427,640,1200] {
            let frame=VillageFraming.compute(width:width,metrics:art)
            let trees=WoodlandGroves.plan(framing:frame)
            #expect(trees==WoodlandGroves.plan(framing:frame))
            #expect(trees.allSatisfy { $0.height<=44 })
            if width>=640 { #expect(Set(trees.map(\.species)).count==5) }
            for fromLeft in [true,false] {
                let edge=trees.filter { !$0.far && (fromLeft ? $0.start==0 : $0.start>0) }
                #expect(edge.count>=2)
                #expect(zip(edge,edge.dropFirst()).allSatisfy { $0.height >= $1.height })
                #expect((edge.last?.height ?? 100)<=18)
            }
        }
    }

    @Test func transitionPlantsUseGapsWithoutEnteringBuildingPlots() {
        let art=AtlasArt()
        for width in [427,640,1200] {
            let frame=VillageFraming.compute(width:width,metrics:art)
            for stage in [1,4,8] {
                let appearance=LandmarkAppearance(stage:stage,base:.mystic,accents:[])
                let levels=Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,stage) })
                let items=frame.layout(level:stage,buildingLevels:levels,leader:.mystic,landmark:appearance,relics:[],metrics:art)
                let placed=VillageComposition.compute(items:items,width:width,level:stage).placements.map(\.item)
                let plants=WoodlandGroves.transitionPlan(framing:frame,items:placed)
                #expect(!plants.isEmpty)
                #expect(plants.allSatisfy { $0.height<=7 })
                for p in plants {
                    #expect(p.x-p.radius>=0 && p.x+p.radius<width)
                    #expect(!placed.contains { p.x+p.radius >= $0.x-1 && p.x-p.radius <= $0.x+$0.width })
                }
            }
        }
    }
}
