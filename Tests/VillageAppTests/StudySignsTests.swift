import AppKit
import Testing
@testable import VillageCore
@testable import VillageApp

private typealias Category = VillageCore.Category

private let a = UUID(), b = UUID(), t0 = Date(timeIntervalSince1970: 0), t1 = Date(timeIntervalSince1970: 600)

@Suite struct StudySignsTests {
    @Test func aSignWaitsForTheFilesAndThenStays() {
        var signs = StudySigns()
        #expect(signs.follow(village: a, studies: [.art: t0]).isEmpty)
        signs.light(inTransit: [.art])
        #expect(signs.showing.isEmpty)
        signs.light(inTransit: [])
        #expect(signs.showing == [.art])
        signs.light(inTransit: [.art])          // more files for the same study
        #expect(signs.showing == [.art])
    }

    @Test func aSignGoesOutWhenTheStudyEnds() {
        var signs = StudySigns()
        _ = signs.follow(village: a, studies: [.art: t0, .tech: t0])
        signs.light(inTransit: [])
        #expect(signs.follow(village: a, studies: [.tech: t0]) == [.art])
        #expect(signs.showing == [.tech])
        #expect(signs.follow(village: a, studies: [.tech: t1]) == [.tech])   // ended, and the next has begun
        #expect(signs.showing.isEmpty)
    }

    @Test func anotherVillageStartsAfresh() {
        var signs = StudySigns()
        _ = signs.follow(village: a, studies: [.art: t0])
        signs.light(inTransit: [])
        #expect(signs.follow(village: b, studies: [:]).isEmpty)
        #expect(signs.showing.isEmpty)
    }
}

@MainActor @Suite struct StudySignsInTheVillageTests {
    private let art = AtlasArt()

    private func view(reduced: Bool = false) -> VillageView {
        VillageView(logicalSize: CGSize(width: 640, height: 400), pixelScale: 1, art: art,
                    reduceAmbientMotion: { reduced }, residentSeed: 17)
    }

    private func village(studying: Set<Category> = []) -> Village {
        var village = Village.demo(level: 8, leader: .mystic)
        village.placedRelics = []
        for c in studying { village.studies[c] = Study(startedAt: t0) }
        return village
    }

    private func run(_ view: VillageView, seconds: Int) {
        for _ in 0..<(seconds * 10) { view.tick(dt: 0.1) }
    }

    @Test func theSignComesOnOnceTheFileHasArrived() {
        let view = view()
        view.show(village: village(), groundInset: 4, sky: .day)
        view.spawnDeletion([.art])
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        #expect(view.filesInTown.map(\.category) == [.art])
        #expect(view.studySignsInTown.isEmpty)
        var ticks = 0
        while !view.filesInTown.isEmpty, ticks < 3000 {
            view.tick(dt: 0.1)
            ticks += 1
            if !view.filesInTown.isEmpty { #expect(view.studySignsInTown.isEmpty) }
        }
        #expect(ticks > 1 && view.filesInTown.isEmpty)
        #expect(view.studySignsInTown == [.art])
    }

    @Test func aStudyThatEndedUnseenLeavesNoSign() {
        let view = view()
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        view.show(village: village(), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.studySignsInTown.isEmpty)
    }

    @Test func aFinishedStudyBurstsOnce() {
        let view = view()
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.studySignsInTown == [.art])
        let before = view.sparklesInTown
        view.show(village: village(), groundInset: 4, sky: .day)
        let burst = view.sparklesInTown
        #expect(burst > before)
        view.show(village: village(), groundInset: 4, sky: .day)
        #expect(view.sparklesInTown == burst)
    }

    @Test(arguments: [false, true])
    func reducedMotionShowsNoRepeatingSparkles(reduced: Bool) {
        let view = view(reduced: reduced)
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        var most = 0
        for _ in 0..<600 {
            view.tick(dt: 0.1)
            most = max(most, view.sparklesInTown)
        }
        #expect(view.studySignsInTown == [.art])
        #expect(reduced ? most == 0 : most > 0)
    }

    @Test func atNightTheStudyKeepsItsWindowsWarm() throws {
        let view = view(), town = village(studying: [.art])
        let items = VillageFraming.compute(width: 640, metrics: art).layout(
            level: town.level,
            buildingLevels: Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, town.buildingLevel($0)) }),
            leader: town.leader, landmark: Landmark.appearance(stage: town.level, history: town.landmarkHistory),
            relics: [], metrics: art)
        let building = try #require(VillageLayout.deliveryIndex(for: .art, leader: town.leader, items: items))
        view.show(village: town, groundInset: 4, sky: .night)
        run(view, seconds: 5)
        #expect(view.studyWindowWarmth == [building: 1])
        view.show(village: village(), groundInset: 4, sky: .night)
        run(view, seconds: 6)
        #expect(view.studyWindowWarmth.isEmpty)
    }

    @Test func theWallpaperDoesNotShowStudies() throws {
        func pixels(_ view: VillageView, residents: Bool = true) throws -> Data {
            try #require(view.picture(scale: 1, includeResidentWarmth: residents)!.render()!.dataProvider?.data) as Data
        }
        let studying = view(), idle = view()
        studying.show(village: village(studying: Set(Category.allCases)), groundInset: 4, sky: .night)
        idle.show(village: village(), groundInset: 4, sky: .night)
        for view in [studying, idle] { run(view, seconds: 5) }
        #expect(!studying.studyWindowWarmth.isEmpty)
        #expect(try pixels(studying) == pixels(idle))

        // The residents' own light stays in it.
        for _ in 0..<1000 where !studying.residentWindowWarmth.values.contains(1) {
            for view in [studying, idle] { view.tick(dt: 0.1) }
        }
        #expect(studying.residentWindowWarmth.values.contains(1))
        #expect(try pixels(studying) == pixels(idle))
        #expect(try pixels(studying) != pixels(studying, residents: false))
    }
}
