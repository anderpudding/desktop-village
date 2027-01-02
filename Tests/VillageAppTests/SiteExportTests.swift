#if !DV_RELEASE   // like SiteExport itself
import CoreGraphics
import Foundation
import Testing
@testable import VillageCore
@testable import VillageApp

@MainActor @Suite struct SiteExportTests {
    @Test func everyPlacedPictureIsInTheAtlas() {
        let (image, frames) = SiteExport.atlas(), town = SiteExport.town()
        #expect(image.width <= 1024 && image.height <= 1024)
        #expect(Set(town.villages.keys) == Set(Category.allCases.map(\.rawValue)))
        for levels in town.villages.values {
            #expect(levels.count == 8)
            for item in levels.joined() { #expect(frames[item.frame] != nil) }
        }
        #expect(!town.groves.isEmpty && town.groves.allSatisfy { frames[$0.frame] != nil })
        #expect(frames["building:art:8"]?.w == 38 && frames["building:art:8"]?.h == 34)
        #expect(frames["hall:8"]?.w == 88 && frames["hall:8"]?.h == 61)
        #expect(frames["building:art:8#windows"]?.w == 38)
        #expect(frames["resident:0:carryPassing"]?.h == 11)
        #expect(frames["ground"]?.w == 640)
        // The site must not give relics away.
        #expect(frames.keys.filter { $0.hasPrefix("relic:") } == ["relic:unknown"])
    }

    @Test func picturesDoNotOverlapInTheAtlas() {
        let (image, frames) = SiteExport.atlas()
        var taken = [Bool](repeating: false, count: image.width * image.height)
        var clean = true
        for f in frames.values {
            #expect(f.x >= 0 && f.y >= 0 && f.x + f.w <= image.width && f.y + f.h <= image.height)
            for y in f.y..<(f.y + f.h) { for x in f.x..<(f.x + f.w) {
                if taken[y * image.width + x] { clean = false }
                taken[y * image.width + x] = true
            } }
        }
        #expect(clean)
    }

    @Test func aTreeIsNoWiderThanItsCrown() {
        let frames = SiteExport.atlas().frames
        let trees = WoodlandGroves.plan(framing: VillageFraming.compute(width: 640, metrics: AtlasArt()))
        for (n, tree) in trees.enumerated() { #expect(frames["grove:\(n)"]!.w <= tree.radius * 2 + 4) }
    }

    @Test func smokeRisesFromTheTopOfAPictureInTheAtlas() {
        let frames = SiteExport.atlas().frames, chimneys = SiteExport.town().chimneys
        #expect(!chimneys.isEmpty)
        for (name, outlets) in chimneys {
            #expect(!outlets.isEmpty)
            for o in outlets { #expect(o.x > 0 && o.x < frames[name]!.w && o.y > 0 && o.y <= frames[name]!.h) }
        }
    }

    @Test func theChosenFieldLeadsAndNothingDisappears() {
        for (name, levels) in SiteExport.town().villages {
            #expect(levels[0].contains { $0.frame == "building:\(name):1" })
            #expect(levels[7].contains { $0.frame == "building:\(name):8" })
            for i in 0..<8 {
                let keys = Set(levels[i].map(\.key))
                #expect(keys.count == levels[i].count)
                if i > 0 { #expect(Set(levels[i - 1].map(\.key)).isSubset(of: keys)) }
            }
        }
    }
}
#endif
