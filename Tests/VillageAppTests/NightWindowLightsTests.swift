import AppKit
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct NightWindowLightsTests {
    private let landmark = LandmarkAppearance(stage:8,base:.mystic,accents:[])

    private func content(_ sky: SkyPhase = .night, width: Int = 640) -> Backdrop.Content {
        let art = AtlasArt(), frame = VillageFraming.compute(width:width,metrics:art)
        let levels = Dictionary(uniqueKeysWithValues:VillageCore.Category.allCases.map { ($0,8) })
        return .init(width:width,height:360,groundY:11,sky:sky,
                     items:frame.layout(level:8,buildingLevels:levels,leader:.mystic,landmark:landmark,relics:[],metrics:art),
                     landmark:landmark,framing:frame)
    }

    @Test func mullionedPanesShareOneWindowWhileStripsAndColouredLightsStaySteady() {
        let source = PixelCanvas(width:30,height:16)
        source.rect(2,2,3,3,Pal.lamp)
        source.rect(3,2,1,3,Pal.wood);source.rect(2,3,3,1,Pal.wood)
        source.rect(15,2,3,3,Pal.lamp)
        source.rect(2,12,9,1,Pal.lamp)
        source.rect(23,2,4,4,Pal.magic)
        let groups = NightWindowLights.groups(in:source)
        #expect(groups.count==2)
        #expect(groups.map(\.count)==[4,9])
        #expect(groups.allSatisfy { $0.allSatisfy { $0.y<10 && $0.x<20 } })
    }

    @Test func onlyNightHasMovingWindowsAndSomeWindowsAlwaysRemainSteady() {
        let art = AtlasArt()
        for sky in SkyPhase.allCases {
            let c = content(sky,width:1200)
            let lights = NightWindowLights(c,art:art,foreground:Backdrop.foreground(c,art:art,includeTrees:false))
            if sky == .night {
                #expect(lights.windows.count>20)
                #expect(lights.windows.contains { $0.isAnimated })
                #expect(lights.windows.contains { !$0.isAnimated })
                #expect(lights.sprites(at:0).count==lights.windows.filter(\.isAnimated).count)
            } else {
                #expect(lights.windows.isEmpty && !lights.hasMotion)
                #expect(lights.sprites(at:20).isEmpty)
            }
        }
    }

    @Test func windowsHaveIndependentLongCyclesWithoutBlackoutsOrAbruptSteps() {
        let art = AtlasArt(), c = content()
        let lights = NightWindowLights(c,art:art,foreground:Backdrop.foreground(c,art:art,includeTrees:false))
        let windows = lights.windows.filter(\.isAnimated)
        var sequences = Set<[Int]>()
        for window in windows {
            #expect((22...38).contains(NightWindowLights.period(seed:window.seed)))
            let sequence = (0..<241).map { NightWindowLights.level(time:Double($0)/4,seed:window.seed) }
            sequences.insert(sequence)
            #expect(sequence.allSatisfy { (0...8).contains($0) })
            #expect(zip(sequence,sequence.dropFirst()).allSatisfy { abs($0-$1)<=1 })
            #expect(sequence.min()==0 && sequence.max()==8)
        }
        #expect(sequences.count>max(1,windows.count/2))
        #expect(NightWindowLights.brightness(level:0)==0.94)
        #expect(NightWindowLights.brightness(level:8)==1)
    }

    @Test func actualVisibleMasksNeverPaintOverFramesRoofsOrAnOccludingBuilding() throws {
        let art = AtlasArt(), c = content()
        let front = Backdrop.foreground(c,art:art,includeTrees:false)
        let source = PixelCanvas(width:front.width,height:front.height)
        source.draw(front,x:0,y:0)
        let lights = NightWindowLights(c,art:art,foreground:front)
        let mask = Set(lights.windows.filter(\.isAnimated).flatMap(\.pixels))
        #expect(!mask.isEmpty)
        for time in [0.0,7.0,19.0] {
            let rendered = PixelCanvas(width:front.width,height:front.height)
            rendered.draw(front,x:0,y:0)
            for s in lights.sprites(at:time) { rendered.draw(s.image,x:s.x,y:s.y) }
            var changed = 0
            for y in 0..<front.height { for x in 0..<front.width {
                let before = source.color(x,y), after = rendered.color(x,y)
                if before != after {
                    changed+=1
                    #expect(mask.contains(.init(x:x,y:y)))
                    let a = try #require(before), b = try #require(after)
                    for shift: UInt32 in [0,8,16] {
                        let original = Int((a >> shift)&255), current = Int((b >> shift)&255)
                        #expect(current<=original && current>=Int(Double(original)*0.94))
                    }
                }
            } }
            #expect(changed>0)
        }
        // A rear window hidden by the front wall must not reappear as an overlay.
        let paired = Backdrop.Content(width:427,height:180,groundY:11,sky:.night,
                                      items:[.init(kind:.house(variant:2,tall:true),x:80,width:28),
                                             .init(kind:.building(.tech,level:8),x:110,width:38)],landmark:landmark)
        let pairLights = NightWindowLights(paired,art:art,foreground:Backdrop.foreground(paired,art:art,includeTrees:false))
        #expect(pairLights.windows.flatMap(\.pixels).allSatisfy { $0.x>=85 })
    }

    @Test func windowSpritesReuseCachedFramesAtFixedIntegerPositions() throws {
        let art = AtlasArt(), c = content()
        let lights = NightWindowLights(c,art:art,foreground:Backdrop.foreground(c,art:art,includeTrees:false))
        let window = try #require(lights.windows.first(where:{ $0.isAnimated }))
        let first = lights.sprites(at:0), looped = lights.sprites(at:NightWindowLights.period(seed:window.seed))
        #expect(first[0].image === looped[0].image)
        #expect(first[0].x==looped[0].x && first[0].y==looped[0].y)
    }

    @MainActor @Test func reduceMotionFreezesTheNightSceneAndWallpaperMatchesTheCurrentFrame() throws {
        var reduced = false
        var village = Village.demo(level:8,leader:.mystic)
        // Wallpaper intentionally omits transient relic glints; keep this ambient comparison free of them.
        village.placedRelics=[]
        let points=village.points
        let view = VillageView(logicalSize:CGSize(width:427,height:267),pixelScale:1,art:AtlasArt(),
                               reduceAmbientMotion:{ reduced })
        view.show(village:village,groundInset:4,sky:.night)
        for _ in 0..<200 { view.tick(dt:0.1) }
        let before = try #require(view.picture(scale:1)?.render())
        reduced=true
        for _ in 0..<200 { view.tick(dt:0.1) }
        let after = try #require(view.picture(scale:1)?.render())
        // Exclude residents walking along the bottom; the ambient scene above them is frozen.
        let region = CGRect(x:0,y:0,width:427,height:240)
        #expect(before.cropping(to:region)?.dataProvider?.data as Data?
                == after.cropping(to:region)?.dataProvider?.data as Data?)
        let live=PixelCanvas(width:427,height:267),wallpaper=PixelCanvas(width:427,height:267)
        live.draw(view.snapshot(),x:0,y:0);wallpaper.draw(after,x:0,y:0)
        var differences:[String]=[]
        for y in 0..<267 { for x in 0..<427 where live.color(x,y) != wallpaper.color(x,y) {
            if differences.count<8 { differences.append("\(x),\(y): \(String(describing:live.color(x,y))) / \(String(describing:wallpaper.color(x,y)))") }
        } }
        #expect(differences.isEmpty,"Visible snapshot/wallpaper differences: \(differences)")
        #expect(village.level==8 && village.points==points)
    }
}
