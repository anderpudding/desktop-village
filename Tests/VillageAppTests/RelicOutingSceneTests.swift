import AppKit
import Testing
@testable import VillageCore
@testable import VillageApp

@Suite @MainActor struct RelicOutingSceneTests {
    private func view(_ relics: [String], sky: SkyPhase = .day, reduced: Bool = true) -> VillageView {
        let view = VillageView(logicalSize: CGSize(width: 640, height: 400), pixelScale: 1, art: AtlasArt(),
                               reduceAmbientMotion: { reduced }, residentSeed: 17)
        view.show(village: village(relics), groundInset: 4, sky: sky)
        return view
    }

    private func village(_ relics: [String]) -> Village {
        var village = Village.demo(level: 8, leader: .mystic)
        village.id = Self.id
        village.placedRelics = relics
        return village
    }

    private static let id = UUID()

    private func run(_ view: VillageView, atMost seconds: Double = 1500, until done: () -> Bool) -> Bool {
        for _ in 0..<Int(seconds / 0.1) {
            if done() { return true }
            view.tick(dt: 0.1)
        }
        return done()
    }

    private func carrier(_ view: VillageView) -> VillagerState? { view.residentsInTown.first { $0.relic != nil } }
    private func isShowing(_ view: VillageView) -> Bool {
        view.residentsInTown.contains { $0.encounter?.isSurprised == true }
    }

    private func bytes(_ image: CGImage) -> Data { image.dataProvider!.data! as Data }

    @Test func relicsNoLongerStandInTheVillage() {
        let full = view(RelicCatalog.all.map(\.id)).snapshot(), empty = view([]).snapshot()
        #expect(bytes(full) == bytes(empty))
    }

    @Test(arguments: ["monday_mug", "new_year_bell"])
    func aCarriedRelicIsDrawn(relic: String) throws {
        let view = view([relic])
        #expect(view.relicSpritesInTown == 0)
        try #require(run(view) { carrier(view) != nil })
        for _ in 0..<1200 {
            #expect(view.relicSpritesInTown == (carrier(view) == nil ? 0 : 1))
            view.tick(dt: 0.1)
        }
        #expect(carrier(view) == nil)
    }

    @Test(arguments: [true, false])
    func theMarkFollowsTheSurprise(reduced: Bool) {
        let view = view(["monday_mug"], reduced: reduced)
        var marks = 0
        for _ in 0..<15_000 {
            #expect(view.surpriseMarksInTown == view.residentsInTown.count { $0.encounter?.isSurprised == true })
            marks = max(marks, view.surpriseMarksInTown)
            view.tick(dt: 0.1)
        }
        #expect(marks == 1)
    }

    @Test func aNewRelicReachesTheVillageOnShow() throws {
        let view = view([])
        try #require(!run(view, atMost: 100) { carrier(view) != nil })
        view.show(village: village(["paper_boat"]), groundInset: 4, sky: .day)
        try #require(run(view, atMost: 120) { carrier(view) != nil })
        #expect(carrier(view)?.relic == "paper_boat")
    }

    @Test func theWallpaperLeavesTheCarrierOut() throws {
        let view = view(["new_year_bell"])
        func residents() throws -> Int {
            try #require(view.picture(scale: 1)).sprites.count { $0.image.width == 7 && $0.image.height == 11 }
        }
        let visible = { view.residentsInTown.count { $0.visit?.isVisible != false } }
        let others = try residents() - visible()   // scenery that happens to be as large
        try #require(run(view) { carrier(view) != nil })
        #expect(try residents() - others == visible() - 1)
    }

    @Test func resizingLeavesNothingBehind() throws {
        let view = view(["new_year_bell"])
        try #require(run(view) { isShowing(view) })
        #expect(view.relicSpritesInTown == 1 && view.surpriseMarksInTown == 1)
        view.setFrameSize(NSSize(width: 1440, height: 900))
        #expect(view.relicSpritesInTown == 0 && view.surpriseMarksInTown == 0)
    }

    @Test func switchingToAnIdenticalStreetClearsTheShowingImmediately() throws {
        let view = view(["monday_mug"])
        try #require(run(view) { isShowing(view) })
        #expect(view.relicSpritesInTown == 1 && view.surpriseMarksInTown == 1)
        var next = village([])
        next.id = UUID()
        view.show(village: next, groundInset: 4, sky: .day)
        #expect(carrier(view) == nil)
        #expect(view.residentsInTown.allSatisfy { $0.encounter == nil })
        #expect(view.relicSpritesInTown == 0 && view.surpriseMarksInTown == 0)
        view.tick(dt: 0.1)
        #expect(view.relicSpritesInTown == 0 && view.surpriseMarksInTown == 0)
    }

    @Test func preciousRelicsGlintOnTheWay() throws {
        for (relic, glints) in [("new_year_bell", true), ("monday_mug", false)] {
            let view = view([relic])
            try #require(run(view) { carrier(view) != nil })
            var seen = false
            while carrier(view) != nil { seen = seen || view.sparklesInTown > 0; view.tick(dt: 0.1) }
            #expect(seen == glints)
        }
    }
}
