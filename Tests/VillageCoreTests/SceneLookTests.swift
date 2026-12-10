import Testing
import Foundation
import CoreGraphics
@testable import VillageCore

private typealias Category = VillageCore.Category

@Suite struct SceneLookTests {
    private let village = Village(region: .meadow)
    private let frame = CGRect(x: -1728, y: 323, width: 1728, height: 1117)

    private func look(_ content: ScreenContent, villages: [Village], visible: CGRect? = nil,
                      dock: DockPlacement = .auto, sky: SkyMode = .fixed(.night)) -> SceneLook {
        SceneLook.resolve(content: content, villages: villages, skyMode: sky, dockPlacement: dock,
                          frame: frame, visibleFrame: visible ?? frame, date: Date(timeIntervalSince1970: 1_800_000_000), calendar: .current)
    }

    @Test func groundInsetIsWholeLogicalPixelsAndNeverUnderTheDock() {
        #expect(GroundInset.logicalPixels(points: 4, pixelScale: 3) == 2)
        #expect(GroundInset.logicalPixels(points: 0, pixelScale: 3) == 0)
        #expect(GroundInset.logicalPixels(points: 84, pixelScale: 4) == 21)
        #expect(GroundInset.logicalPixels(points: 85, pixelScale: 4) == 22)
        #expect(GroundInset.logicalPixels(points: -5, pixelScale: 4) == 0)
        #expect(GroundInset.logicalPixels(points: .nan, pixelScale: 4) == 0)
        #expect(GroundInset.logicalPixels(points: 10, pixelScale: 0) == 0)
    }

    @Test func villageScreenShowsItsVillage() {
        let l = look(.village(village.id), villages: [Village(region: .desert), village])
        #expect(l.village == village)
        #expect(l.sky == .night)
        #expect(l.groundInset == 4)
    }

    @Test func skyOnlyOrUnknownVillageShowsNoVillage() {
        #expect(look(.skyOnly, villages: [village]).village == nil)
        #expect(look(.village(UUID()), villages: [village]).village == nil)
    }

    @Test func insetFollowsTheDock() {
        var visible = frame
        visible.origin.y += 90
        #expect(look(.skyOnly, villages: [], visible: visible).groundInset == 90)
        #expect(look(.skyOnly, villages: [], visible: visible, dock: .screenBottom).groundInset == 0)
    }

    @Test func relicsGlintByGrade() {
        #expect(RelicGrade.common.glintInterval == nil)
        let others = [RelicGrade.rare, .epic, .legendary].map { $0.glintInterval! }
        #expect(others == others.sorted(by: >) && others.allSatisfy { $0 > 0 })
        #expect(RelicGrade.ofRelic(id: "new_year_bell") == .legendary)
        #expect(RelicGrade.ofRelic(id: "no such relic") == .common)
    }

    #if !DV_RELEASE
    @Test func demoVillageHasTheRequestedLevel() {
        for level in 1...8 {
            for leader in Category.allCases {
                let v = Village.demo(level: level, leader: leader)
                #expect(v.level == level)
                #expect(v.leader == leader)
                #expect(v.landmarkHistory.count == level - 1)
                if level > 1 { #expect(Leader.leader(points: v.points, previous: nil) == leader) }
                #expect(v.placedRelics.allSatisfy { RelicCatalog.relic(id: $0) != nil })
            }
        }
        #expect(Village.demo(level: 99).level == 8)
        #expect(Village.demo(level: -1).level == 1)
        #expect(Village.demo(level: 5).id == Village.demo(level: 5).id)
    }
    #endif
}
