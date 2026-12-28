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

/// One at a time: all at once they keep the main actor busy past the deadlines of other tests.
@MainActor @Suite(.serialized) struct StudySignsInTheVillageTests {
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

    /// Where the view puts everything.
    private func items(of town: Village) -> [PlacedItem] {
        VillageFraming.compute(width: 640, metrics: art).layout(
            level: town.level,
            buildingLevels: Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, town.buildingLevel($0)) }),
            leader: town.leader, landmark: Landmark.appearance(stage: town.level, history: town.landmarkHistory),
            relics: [], metrics: art)
    }

    private func door(_ c: Category, in town: Village) throws -> Double {
        try #require(VillageLayout.deliveryX(for: c, leader: town.leader, items: items(of: town)))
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
        let view = view(reduced: true)   // no repeating sparkles; the single burst stays
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.studySignsInTown == [.art])
        view.show(village: village(), groundInset: 4, sky: .day)
        #expect(view.sparklesInTown == 0)
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 14)
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 14)
        view.show(village: village(), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 14)
    }

    /// Right after the tick that made them, the sparkles of a burst are less than two pixels from its middle.
    private func burst(_ view: VillageView, at x: Double) -> Int {
        view.sparkleXsInTown.filter { abs($0 - x) < 2 }.count
    }

    @Test func sixStudiesEndingTogetherAllBurst() throws {
        let view = view()
        view.show(village: village(studying: Set(Category.allCases)), groundInset: 4, sky: .day)
        view.show(village: village(), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        for c in Category.allCases { #expect(burst(view, at: try door(c, in: village())) == 14) }
    }

    @Test func studiesThatEndUnseenBurstOncePerBuilding() throws {
        let view = view()
        for _ in 0..<3 {
            view.show(village: village(studying: [.art, .tech]), groundInset: 4, sky: .day)
            view.show(village: village(studying: [.tech]), groundInset: 4, sky: .day)
            view.show(village: village(), groundInset: 4, sky: .day)
        }
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 28)
        for c in [Category.art, .tech] { #expect(burst(view, at: try door(c, in: village())) == 14) }
    }

    @Test func aBurstDoesNotPlayOverAnotherVillage() {
        let view = view()
        func other(studying: Set<Category> = []) -> Village {
            var other = village(studying: studying)
            other.id = b
            return other
        }
        // Not yet played.
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        view.show(village: village(), groundInset: 4, sky: .day)
        view.show(village: other(), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 0)
        // Playing.
        view.show(village: other(studying: [.art]), groundInset: 4, sky: .day)
        view.show(village: other(), groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(view.sparklesInTown == 14)
        view.show(village: village(), groundInset: 4, sky: .day)
        #expect(view.sparklesInTown == 0)
    }

    @Test func theBurstIsAtTheNewBuilding() throws {
        var before = village(studying: [.art]), after = village()
        before.points[.art] = 0
        after.points[.art] = 1
        #expect(before.buildingLevel(.art) == 0 && after.buildingLevel(.art) == 1)
        let old = try door(.art, in: before), new = try door(.art, in: after)
        #expect(abs(old - new) > 4)
        let view = view()
        view.show(village: before, groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        view.show(village: after, groundInset: 4, sky: .day)
        view.tick(dt: 0.1)
        #expect(burst(view, at: new) == 14)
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

    /// A single pixel is easy to miss, so a study's sparkle opens into a small star and closes again.
    @Test func aStudySparklesWithAStarEveryOtherSecond() {
        let view = view()
        view.show(village: village(studying: [.art]), groundInset: 4, sky: .day)
        var stars = 0, wasOpen = false, closed = false
        for _ in 0..<600 {   // a minute
            view.tick(dt: 0.1)
            let isOpen = view.starsInTown > 0
            if isOpen, !wasOpen { stars += 1 }
            if !isOpen, view.sparklesInTown > 0 { closed = true }
            wasOpen = isOpen
        }
        #expect(stars >= 25 && closed)
        view.show(village: village(), groundInset: 4, sky: .day)
        run(view, seconds: 3)
        #expect(view.starsInTown == 0 && view.sparklesInTown == 0)
    }

    @Test func atNightTheStudyKeepsItsWindowsWarm() throws {
        let view = view(), town = village(studying: [.art])
        let items = items(of: town)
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
