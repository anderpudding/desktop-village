import CoreGraphics
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct WoodlandSceneryTests {
    @Test func everyFoundationSharesTheGroundLineAndHousesFitBetweenResearchBuildings() {
        let art = AtlasArt()
        for width in [427, 640, 1200] {
            for level in [1,4,8] {
                let appearance = LandmarkAppearance(stage: level, base: .mystic, accents: [])
                let levels = Dictionary(uniqueKeysWithValues: VillageCore.Category.allCases.map { ($0, level) })
                let frame=VillageFraming.compute(width:width,metrics:art)
                let items=frame.layout(level:level,buildingLevels:levels,leader:.mystic,
                                       landmark:appearance,relics:[],metrics:art)
                #expect(items.allSatisfy { $0.x >= 0 && $0.x+$0.width <= width })
                #expect(zip(items,items.dropFirst()).allSatisfy { $0.x+$0.width <= $1.x })
                let homes = items.filter { if case .house = $0.kind { true } else { false } }
                #expect(homes.count >= 2)
                let base = 11
                let content = Backdrop.Content(width: width, height: 360, groundY: base, sky: .day,
                                               items: items, landmark: appearance, framing:frame)
                let backdrop = PixelCanvas(width: width,height: 360)
                backdrop.draw(Backdrop.bake(content,art: art),x: 0,y: 0)
                let composition = VillageComposition.compute(items:items,width:width,level:level)
                var feet: [Int:RGB] = [:]
                for placement in composition.drawOrder {
                    let item = placement.item
                    let image = art.image(for:item.kind,landmark:appearance)
                    let sprite = PixelCanvas(width:image.width,height:image.height)
                    sprite.draw(image,x:0,y:0)
                    for x in 0..<image.width {
                        if let color = sprite.color(x,0) {
                            feet[item.x+x] = HourLight.of(.day).apply(placement.isRear ? VillageComposition.rearColor(color) : color)
                        }
                    }
                }
                for (x,color) in feet {
                    #expect(backdrop.color(x,base)==color,
                            "Visible front and rear foundations share the same horizontal row")
                }

            }
        }
    }

    @Test func smallVergePreservesTheSkyAndIsDeterministic() {
        let content = Backdrop.Content(width: 640,height: 360,groundY: 11,sky: .day,
                                       items: [],landmark: .init(stage: 1,base: nil,accents: []))
        func draw() -> PixelCanvas {
            let canvas = PixelCanvas(width: 640,height: 360)
            WoodlandScenery.draw(canvas,content)
            return canvas
        }
        let first = draw(),second = draw()
        #expect(first.image().dataProvider?.data as Data? == second.image().dataProvider?.data as Data?)
        for x in 0..<640 {
            #expect(first.color(x,10) != nil)
            #expect(first.color(x,16) == nil, "The verge must not become a raised terrain layer")
        }
    }

    @Test func homesHaveReadableDomesticScaleAndDifferentRoofHeights() {
        let art = AtlasArt(),hall = LandmarkAppearance(stage: 4,base: .mystic,accents: [])
        var heights = Set<Int>()
        for variant in 0..<VillageLayout.houseVariantCount {
            for tall in [false,true] {
                let image = art.image(for: .house(variant: variant,tall: tall),landmark: hall)
                #expect(image.width >= 22 && image.width <= 32)
                #expect(image.height <= 40)
                heights.insert(image.height)
            }
        }
        #expect(heights.count >= 5)
    }

    @Test func houseAndHallWallsTouchTheGroundWithoutIsolatedFootpaths() {
        let art=AtlasArt()
        var kinds:[PlacedKind] = (1...8).map { _ in .landmark }
        kinds += (0..<VillageLayout.houseVariantCount).flatMap { variant in [PlacedKind.house(variant:variant,tall:false),.house(variant:variant,tall:true)] }
        for (i,kind) in kinds.enumerated() {
            let appearance=LandmarkAppearance(stage:min(8,i+1),base:.mystic,accents:[])
            let image=art.image(for:kind,landmark:appearance)
            let sprite=PixelCanvas(width:image.width,height:image.height)
            sprite.draw(image,x:0,y:0)
            let contact=(0..<image.width).filter { sprite.color($0,0) != nil }.count
            #expect(Double(contact)/Double(image.width)>0.65,
                    "A broad wall base must touch the ground, not a narrow connector or step")
        }
    }

    @MainActor @Test func flatStreetAndCarriedFilesRenderAtEveryStageWithoutMutatingProgress() throws {
        for level in [1,4,8] {
            let village = Village.demo(level: level,leader: .mystic)
            let points = village.points
            let view = VillageView(logicalSize: CGSize(width: 427,height: 267),pixelScale: 3,art: AtlasArt())
            view.show(village: village,groundInset: 4,sky: .night)
            view.spawnDeletion(Array(VillageCore.Category.allCases))
            for _ in 0..<450 { view.tick(dt: 1.0/30) }
            let picture = try #require(view.picture(scale: 1)?.render())
            #expect(picture.width > 0 && picture.height > 0)
            #expect(village.points == points && village.level == level)
        }
    }
}
