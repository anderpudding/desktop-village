import CoreGraphics
import Foundation
import ImageIO
import Testing
import VillageCore
@testable import VillageApp

@Suite struct ChimneySmokeTests {
    private let landmark = LandmarkAppearance(stage:8,base:.mystic,accents:[])

    @Test func outletsSitImmediatelyAboveTheNineteenAuthoredChimneys() throws {
        let art = AtlasArt()
        let kinds = (2...7).flatMap { variant in
            [PlacedKind.house(variant:variant,tall:false),.house(variant:variant,tall:true)]
        } + (2...8).map { PlacedKind.building(.tech,level:$0) }
        #expect(kinds.count==19)
        for kind in kinds {
            let image = art.image(for:kind,landmark:landmark)
            let outlets = art.chimneyOutlets(for:kind,landmark:landmark)
            #expect(outlets.count==1)
            let outlet = try #require(outlets.first)
            #expect(outlet.y==image.height)
            let canvas = PixelCanvas(width:image.width,height:image.height+1)
            canvas.draw(image,x:0,y:0)
            for dx in -1...1 {
                let color = try #require(canvas.color(outlet.x+dx,outlet.y-1))
                #expect([RGB(0xaaa89b),0x7b7d7d,0x50555d].contains(color))
                #expect(canvas.color(outlet.x+dx,outlet.y)==nil)
            }
        }
    }

    @Test func roofsWithoutChimneysAndMissingOrOlderAssetsNeverEmitSmoke() throws {
        let kinds: [PlacedKind] = [.landmark,.house(variant:0,tall:true),.house(variant:1,tall:false),
                                  .building(.tech,level:1),.building(.mystic,level:8),.building(.art,level:8),
                                  .building(.history,level:8),.building(.music,level:8),.building(.trade,level:8)]
        let art = AtlasArt()
        for kind in kinds { #expect(art.chimneyOutlets(for:kind,landmark:landmark).isEmpty) }
        let missing = AtlasArt(rootURL:URL(fileURLWithPath:"/nonexistent-desktop-village-smoke-art"))
        #expect(missing.chimneyOutlets(for:.house(variant:2,tall:true),landmark:landmark).isEmpty)
        #expect(AtlasArt(edition:"woodland-v2").chimneyOutlets(for:.building(.tech,level:8),landmark:landmark).isEmpty)
        // Even a compatible-looking legacy fallback must not inherit a skyline anchor.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let legacy = root.appendingPathComponent("meadow/houses/house_2_tall.png")
        try FileManager.default.createDirectory(at:legacy.deletingLastPathComponent(),withIntermediateDirectories:true)
        let destination = CGImageDestinationCreateWithURL(legacy as CFURL,"public.png" as CFString,1,nil)!
        CGImageDestinationAddImage(destination,art.image(for:.house(variant:2,tall:true),landmark:landmark),nil)
        #expect(CGImageDestinationFinalize(destination))
        #expect(AtlasArt(rootURL:root).chimneyOutlets(for:.house(variant:2,tall:true),landmark:landmark).isEmpty)
    }

    #if !DV_RELEASE
    @Test func researchArtStudyUsesTheDisplayedChimneyRatherThanTheSavedLevel() {
        let art = AtlasArt(), study = ResearchArtStudy(art:AtlasArt(),level:8)
        let requested = PlacedKind.building(.tech,level:2)
        #expect(study.chimneyOutlets(for:requested,landmark:landmark)
                == art.chimneyOutlets(for:.building(.tech,level:8),landmark:landmark))
        #expect(study.chimneyOutlets(for:requested,landmark:landmark)
                != art.chimneyOutlets(for:requested,landmark:landmark))
    }
    #endif

    @Test func rearHouseOutletFollowsItsMovedRoofAndForegroundOccludesTheWisps() throws {
        let art = AtlasArt()
        let content = Backdrop.Content(width:427,height:180,groundY:11,sky:.day,
                                       items:[.init(kind:.house(variant:2,tall:true),x:80,width:28),
                                              .init(kind:.building(.tech,level:8),x:110,width:38)],landmark:landmark)
        let smoke = ChimneySmoke(content,art:art)
        let rear = try #require(smoke.emitters.first(where: { $0.isRear }))
        let placement=try #require(VillageComposition.compute(items:content.items,width:427,level:8).placements.first(where: { $0.isRear }))
        let outlet=try #require(art.chimneyOutlets(for:placement.item.kind,landmark:landmark).first)
        #expect(placement.item.x != 80)
        #expect(rear.x==placement.item.x+outlet.x && rear.y==content.groundY+outlet.y)
        #expect(smoke.emitters.count==2)
        let front = Backdrop.foreground(content,art:art,includeTrees:false)
        let layer = PixelCanvas(width:427,height:180), combined = PixelCanvas(width:427,height:180)
        layer.draw(front,x:0,y:0)
        for sprite in smoke.sprites(at:4) { combined.draw(sprite.image,x:sprite.x,y:sprite.y) }
        combined.draw(front,x:0,y:0)
        for y in 0..<front.height { for x in 0..<427 {
            if let color = layer.color(x,y) { #expect(combined.color(x,y)==color) }
        } }
    }

    @Test func sharedWispsAreSmallTranslucentStaggeredAndLoopWithoutAllocatingNewImages() throws {
        for phase in SkyPhase.allCases {
            let frames = ChimneySmoke.makeFrames(phase:phase)
            #expect(frames.count==64)
            #expect(Set(frames.compactMap { $0.dataProvider?.data as Data? }).count>32)
            for image in frames {
                #expect(image.width==13 && image.height==18)
                let bytes = [UInt8](try #require(image.dataProvider?.data) as Data)
                let alpha = stride(from:3,to:bytes.count,by:4).map { bytes[$0] }
                #expect(alpha.max()!<=77)
                #expect(alpha.filter { $0>0 }.count<=26)
                #expect(alpha.prefix(13).allSatisfy { $0==0 },"The top row stays clear; wisps disappear low above the roof")
            }
        }
        #expect(ChimneySmoke.frameIndex(time:0,seed:7) != ChimneySmoke.frameIndex(time:0,seed:29))
        #expect(ChimneySmoke.frameIndex(time:0,seed:7)==ChimneySmoke.frameIndex(time:16,seed:7))
        let art = AtlasArt()
        let smoke = ChimneySmoke(.init(width:427,height:180,groundY:11,sky:.day,
                                      items:[.init(kind:.house(variant:2,tall:true),x:80,width:28)],landmark:landmark),art:art)
        let first = smoke.sprites(at:0), looped = smoke.sprites(at:16)
        #expect(first[0].image === looped[0].image)
        #expect(first[0].x==looped[0].x && first[0].y==looped[0].y)
    }
}
