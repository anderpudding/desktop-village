import AppKit
import Foundation
import Testing
import VillageCore
@testable import VillageApp

@Suite struct AmbientSceneTests {
    @Test func transparentCloudPixelsCompositeAndWrapWithoutAnOpaqueRectangle() throws {
        let cloud = PixelCanvas(width:4,height:2)
        cloud.wrapsX = true
        cloud.blend(-1,0,0xffffff,0.5)
        let image = cloud.image()
        let data = try #require(image.dataProvider?.data) as Data
        #expect(data.contains(128))
        let sky = PixelCanvas(width:4,height:2)
        sky.rect(0,0,4,2,0x204060)
        sky.draw(image,x:0,y:0)
        #expect(sky.color(0,0)==0x204060)
        let actual = try #require(sky.color(3,0))
        for shift: UInt32 in [0,8,16] {
            let expected = Int((mix(0x204060,0xffffff,0.5) >> shift)&255)
            #expect(abs(Int((actual >> shift)&255)-expected)<=1)
        }
    }

    @Test func windKeepsRootsFixedAndMovesCrownsByAtMostOnePixel() {
        for species in WoodlandGroves.Species.allCases {
            let source = PixelCanvas(width:31,height:45)
            WoodlandGroves.drawTree(source,tree:.init(species:species,x:15,height:44,radius:13,
                                                      far:false,seed:43,start:0,end:31),ground:0)
            let frames = AmbientScene.windFrames(source.image())
            #expect(Set(frames.compactMap { $0.dataProvider?.data as Data? }).count>=3)
            for image in frames {
                let frame = PixelCanvas(width:image.width,height:image.height)
                frame.draw(image,x:0,y:0)
                for y in 0..<45 { for x in 0..<31 {
                    if let color = source.color(x,y) {
                        if y<=15 { #expect(frame.color(x+1,y)==color) }
                        else { #expect((-1...1).contains { frame.color(x+1+$0,y)==color }) }
                    }
                } }
            }
        }
    }

    @Test func driftUsesDifferentSlowSpeedsAndWrapsByOnePixel() {
        #expect(AmbientScene.cloudSpeeds.allSatisfy { $0>0 && $0<=0.32 })
        #expect(Set(AmbientScene.cloudSpeeds).count==3)
        #expect(AmbientScene.cloudOffset(time:10,band:0,width:640)==1)
        #expect(AmbientScene.cloudOffset(time:10,band:1,width:640)==3)
        let duration = 640/AmbientScene.cloudSpeeds[1]
        #expect(AmbientScene.cloudOffset(time:duration-0.01,band:1,width:640)==639)
        #expect(AmbientScene.cloudOffset(time:duration+0.01,band:1,width:640)==0)
        let poses = (0..<50).map { AmbientScene.windPose(time:Double($0)/4,seed:43) }
        let other = (0..<50).map { AmbientScene.windPose(time:Double($0)/4,seed:89) }
        #expect(poses != other)
        #expect(poses.allSatisfy { (0...4).contains($0) })
    }

    @Test func ticksReuseRasterImagesAndKeepBuildingsAndGroundStill() {
        let art = AtlasArt(), frame = VillageFraming.compute(width:640,metrics:art)
        let landmark = LandmarkAppearance(stage:8,base:.mystic,accents:[])
        let items = frame.layout(level:8,buildingLevels:[:],leader:.mystic,landmark:landmark,relics:[],metrics:art)
        let scene = AmbientScene(.init(width:640,height:360,groundY:11,sky:.sunset,
                                      items:items,landmark:landmark,framing:frame),art:art)
        let before = scene.sprites(at:0), after = scene.sprites(at:20)
        #expect(before.count==after.count)
        #expect(before.last!.image === after.last!.image)
        #expect(before.last!.x==after.last!.x && before.last!.y==after.last!.y)
        // Base, each cloud copy and the mountains are cached unchanged.
        for i in 0..<8 { #expect(before[i].image === after[i].image) }
        #expect(before[3].x != after[3].x)
    }

    @MainActor @Test func sceneryCloudsMoveAndReduceMotionFreezesAmbientTime() throws {
        var reduced = false
        let view = VillageView(logicalSize:CGSize(width:427,height:267),pixelScale:1,art:AtlasArt(),
                               reduceAmbientMotion:{ reduced })
        view.showScenery(groundInset:4,sky:.day)
        let initial = try #require(view.picture(scale:1)?.render()?.dataProvider?.data) as Data
        for _ in 0..<160 { view.tick(dt:0.1) }
        let moving = try #require(view.picture(scale:1)?.render()?.dataProvider?.data) as Data
        #expect(initial != moving)
        reduced = true
        for _ in 0..<160 { view.tick(dt:0.1) }
        let frozen = try #require(view.picture(scale:1)?.render()?.dataProvider?.data) as Data
        #expect(moving==frozen)
        let snapshot = view.snapshot()
        #expect(snapshot.dataProvider?.data as Data? == frozen)
    }
}
