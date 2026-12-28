import CoreGraphics
import Foundation
import ImageIO
import Testing
import VillageCore
import VillageResources
@testable import VillageApp

private let mysticHall = LandmarkAppearance(stage: 4, base: .mystic, accents: [])

@Suite struct AtlasArtTests {
    @Test func packagedSpritesKeepPixelsOrientationAndLayoutWidth() {
        let art = AtlasArt(edition: nil)
        let hall = art.image(for: .landmark, landmark: mysticHall)
        #expect(hall.width == 102 && hall.height == 104)
        #expect(art.width(of: .landmark, landmark: mysticHall) == hall.width)
        let drawn = PixelCanvas(width: hall.width, height: hall.height)
        drawn.draw(hall, x: 0, y: 0)
        #expect(drawn.color(50, 104 - 1 - 19) == Pal.lamp) // top lantern, not flipped
        #expect(drawn.color(32, 0) == 0x50555d) // bottom stone step
        #expect(drawn.color(0, 0) == nil) // transparent corners stay transparent
        let lab = art.image(for: .building(.mystic, level: 4), landmark: mysticHall)
        #expect(lab.width == 48 && lab.height == 56)
        #expect(art.width(of: .building(.mystic, level: 4), landmark: mysticHall) == 48)
        let house = art.image(for: .house(variant: 0, tall: true), landmark: mysticHall)
        #expect(house.width == 14 && house.height == 22)
        #expect(art.villagerFrames(shirt: 0).allSatisfy { $0.width == 5 && $0.height == 9 })
        #expect(art.image(for: .landmark, landmark: mysticHall) === hall)
    }

    @Test func absentStagesVariantsAndRegionsUseTheFallback() throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let fallback = PlaceholderArt()
        let art = AtlasArt(rootURL: root, fallback: fallback)
        let kinds: [PlacedKind] = [.building(.mystic, level: 3), .building(.art, level: 3),
                                  .house(variant: 0, tall: false), .tree(variant: 0), .relic(id: "unknown")]
        for kind in kinds {
            #expect(art.image(for: kind, landmark: mysticHall) === fallback.image(for: kind, landmark: mysticHall))
            #expect(art.width(of: kind, landmark: mysticHall) == fallback.width(of: kind, landmark: mysticHall))
        }
        let firstStage = LandmarkAppearance(stage: 1, base: nil, accents: [])
        #expect(art.image(for: .landmark, landmark: firstStage) === fallback.image(for: .landmark, landmark: firstStage))
        let anotherRegion = AtlasArt(region: "snowpeak", fallback: fallback)
        #expect(anotherRegion.image(for: .landmark, landmark: mysticHall) === fallback.image(for: .landmark, landmark: mysticHall))
    }

    @Test func incompleteWalkCycleFallsBackAsAPair() throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let path = "meadow/actors/villager_0_0.png"
        let target = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: ArtResources.rootURL.appendingPathComponent(path), to: target)
        let fallback = PlaceholderArt()
        let art = AtlasArt(rootURL: root, fallback: fallback)
        let expected = fallback.villagerFrames(shirt: 0)
        let actual = art.villagerFrames(shirt: 0)
        #expect(actual[0] === expected[0] && actual[1] === expected[1])
    }

    @Test func undecodableAndOversizedPNGsFallBack() throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let fallback = PlaceholderArt()
        let broken = root.appendingPathComponent("meadow/buildings/building_mystic_4.png")
        try FileManager.default.createDirectory(at: broken.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not a PNG".utf8).write(to: broken)
        let kind = PlacedKind.building(.mystic, level: 4)
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: kind, landmark: mysticHall)
                === fallback.image(for: kind, landmark: mysticHall))
        let tooWide = PixelCanvas(width: 49, height: 64)
        tooWide.rect(0, 0, 49, 64, Pal.wood)
        try write(tooWide.image(), to: broken)
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: kind, landmark: mysticHall)
                === fallback.image(for: kind, landmark: mysticHall))
    }

    @Test func landmarkAccentsKeepTheBaseCanvasAndOrigin() throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let basePath = "meadow/landmarks/landmark_base_mystic_4.png"
        let target = root.appendingPathComponent(basePath)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: ArtResources.rootURL.appendingPathComponent(basePath), to: target)
        let accent = PixelCanvas(width: 102, height: 104)
        accent.set(10, 5, Pal.magic)
        try write(accent.image(), to: root.appendingPathComponent("meadow/landmarks/landmark_accent_art_4.png"))
        let wrongSize = PixelCanvas(width: 2, height: 2)
        wrongSize.rect(0, 0, 2, 2, Pal.tealLight)
        try write(wrongSize.image(), to: root.appendingPathComponent("meadow/landmarks/landmark_accent_music_4.png"))
        let appearance = LandmarkAppearance(stage: 4, base: .mystic, accents: [.art, .history, .music])
        let art = AtlasArt(rootURL: root)
        let image = art.image(for: .landmark, landmark: appearance)
        #expect(image.width == 102 && image.height == 104)
        let drawn = PixelCanvas(width: 102, height: 104)
        drawn.draw(image, x: 0, y: 0)
        #expect(drawn.color(10, 5) == Pal.magic)
        #expect(drawn.color(50, 84) == Pal.lamp)
        #expect(drawn.color(0, 0) == nil) // wrong-size accent was not drawn
    }

    @Test func suppliedArtFitsTheRealVillageLayout() {
        let art = AtlasArt(edition: nil)
        let village = Village.demo(level: 4, leader: .mystic)
        let appearance = Landmark.appearance(stage: 4, history: village.landmarkHistory)
        let levels = Dictionary(uniqueKeysWithValues: VillageCore.Category.allCases.map {
            ($0, Progression.buildingLevel(points: village.points[$0] ?? 0))
        })
        for width in [427, 480, 640] {
            let items = VillageLayout.compute(level: 4, buildingLevels: levels, leader: .mystic,
                                             landmark: appearance, relics: village.placedRelics,
                                             sceneWidth: width, metrics: art)
            #expect(items.allSatisfy { $0.x >= 0 && $0.x + $0.width <= width })
            #expect(zip(items, items.dropFirst()).allSatisfy { $0.x + $0.width <= $1.x })
            #expect(items.contains { $0.kind == .landmark && $0.width == 102 })
            #expect(items.contains { $0.kind == .building(.mystic, level: 4) && $0.width == 48 })
        }
    }

    @Test func landmarksStillDominateResearchOneLevelAhead() {
        let art = AtlasArt()
        for stage in 1...8 {
            let bases: [VillageCore.Category?] = stage == 1 ? [nil] : VillageCore.Category.allCases.map { $0 }
            for base in bases {
                let appearance = LandmarkAppearance(stage: stage, base: base, accents: [])
                let hall = art.image(for: .landmark, landmark: appearance)
                for category in VillageCore.Category.allCases {
                    let lab = art.image(for: .building(category, level: min(8, stage + 1)), landmark: appearance)
                    #expect(hall.width > lab.width && hall.height > lab.height,
                            "stage \(stage), \(base?.rawValue ?? "neutral"): \(hall.width)x\(hall.height) vs \(category.rawValue) \(lab.width)x\(lab.height)")
                }
            }
        }
    }

    @Test func everyStageFourResearchSpriteIsLoadedFromTheBundle() throws {
        let art = AtlasArt(edition: nil)
        let sizes: [(VillageCore.Category, Int, Int)] = [
            (.art, 44, 46), (.history, 46, 42), (.music, 38, 60),
            (.tech, 48, 49), (.trade, 48, 40), (.mystic, 48, 56),
        ]
        for (category, width, height) in sizes {
            let image = art.image(for: .building(category, level: 4), landmark: mysticHall)
            #expect(image.width == width && image.height == height, "\(category.rawValue)")
            let url = ArtResources.rootURL.appendingPathComponent("meadow/buildings/building_\(category.rawValue)_4.png")
            let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
            let png = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(image.dataProvider?.data as Data? == png.dataProvider?.data as Data?, "\(category.rawValue) must not be a stand-in")
        }
    }

    #if !DV_RELEASE // The art study and its switches are left out of release builds.
    @Test func researchStudyUsesTheSameImagesAndWidthsWithoutChangingTheVillage() throws {
        let options = DemoOptions(environment: ["DV_DEMO_LEVEL": "4", "DV_DEMO_LEADER": "mystic", "DV_DEMO_RESEARCH_ART": "4"])
        let village = try #require(options.village)
        let appearance = Landmark.appearance(stage: village.level, history: village.landmarkHistory)
        let study = options.makeArt(), art = AtlasArt()
        #expect(study is ResearchArtStudy)
        #expect(village.level == 4 && village.buildingLevel(.art) != 4)
        let levels = Dictionary(uniqueKeysWithValues: VillageCore.Category.allCases.map { ($0, village.buildingLevel($0)) })
        for width in [427, 480, 640] {
            let items = VillageLayout.compute(level: village.level, buildingLevels: levels, leader: village.leader,
                                             landmark: appearance, relics: village.placedRelics, sceneWidth: width, metrics: study)
            #expect(items.allSatisfy { $0.x >= 0 && $0.x + $0.width <= width })
            #expect(zip(items, items.dropFirst()).allSatisfy { $0.x + $0.width <= $1.x })
            #expect(items.filter { if case .building = $0.kind { true } else { false } }.count == 6)
            for category in VillageCore.Category.allCases {
                let kind = PlacedKind.building(category, level: village.buildingLevel(category))
                let expected = art.image(for: .building(category, level: 4), landmark: appearance)
                let image = study.image(for: kind, landmark: appearance)
                #expect(image.width == expected.width && image.height == expected.height)
                #expect(study.width(of: kind, landmark: appearance) == image.width)
            }
        }
    }

    @Test func theStudySwitchTakesOnlyAPositiveNumber() {
        #expect(DemoOptions(environment: ["DV_DEMO_STUDY_SECONDS": "40"]).studySeconds == 40)
        #expect(DemoOptions(environment: [:]).studySeconds == nil)
        #expect(DemoOptions(environment: ["DV_DEMO_STUDY_SECONDS": "86400"]).studySeconds == 86_400)
        for invalid in ["0", "-1", "86401", "1e300", "inf", "oops", ""] {
            #expect(DemoOptions(environment: ["DV_DEMO_STUDY_SECONDS": invalid]).studySeconds == nil, "\(invalid)")
        }
    }

    @Test func researchStudyRequiresADemoVillageAndAValidLevel() {
        #expect(DemoOptions(environment: ["DV_DEMO_RESEARCH_ART": "4"]).researchArtLevel == nil)
        for invalid in ["0", "9", "oops"] {
            let options = DemoOptions(environment: ["DV_DEMO_LEVEL": "4", "DV_DEMO_RESEARCH_ART": invalid])
            #expect(options.researchArtLevel == nil)
            #expect(options.makeArt() is AtlasArt)
        }
    }
    #endif

    @Test(arguments:["skyline","cottage"]) func allFortyEightPNGsAreVisibleWithCurrentAndPreviousStageHalls(edition:String) throws {
        let art = AtlasArt(edition:edition)
        for category in VillageCore.Category.allCases {
            for level in 1...8 {
                let url = ArtResources.rootURL.appendingPathComponent("meadow/\(edition)/buildings/building_\(category.rawValue)_\(level).png")
                let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
                let png = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
                for stage in Set([level, max(1, level - 1)]) {
                    let bases: [VillageCore.Category?] = stage == 1 ? [nil] : VillageCore.Category.allCases.map { $0 }
                    for base in bases {
                        let appearance = LandmarkAppearance(stage: stage, base: base, accents: [])
                        let image = art.image(for: .building(category, level: level), landmark: appearance)
                        #expect(image.width == png.width && image.height == png.height)
                        #expect(image.dataProvider?.data as Data? == png.dataProvider?.data as Data?,
                                "\(category.rawValue) \(level), hall \(stage) \(base?.rawValue ?? "neutral") must show the PNG")
                    }
                }
            }
        }
    }

    @Test func everyResearchSequenceGrowsAndRemainsWithinThePixelBudget() {
        let art = AtlasArt()
        for category in VillageCore.Category.allCases {
            var previous = (width: 0, height: 0, pixels: 0)
            for level in 1...8 {
                let image = art.image(for: .building(category, level: level), landmark: mysticHall)
                #expect(image.width <= 48 && image.height <= 64)
                #expect(image.width >= previous.width && image.height >= previous.height)
                let canvas = PixelCanvas(width: image.width, height: image.height)
                canvas.draw(image, x: 0, y: 0)
                var pixels = 0
                for y in 0..<image.height { for x in 0..<image.width where canvas.color(x, y) != nil { pixels += 1 } }
                #expect(pixels > previous.pixels, "\(category.rawValue) \(level) must add visible structure")
                previous = (image.width, image.height, pixels)
            }
        }
    }

    @Test func everyGrowthStageFitsNarrowAndWideScreens() {
        let art = AtlasArt()
        for stage in 1...8 {
            for base in VillageCore.Category.allCases {
                let appearance = LandmarkAppearance(stage: stage, base: base, accents: [])
                for width in [427, 480, 640] {
                    let levels = Dictionary(uniqueKeysWithValues: VillageCore.Category.allCases.map { ($0, min(8, stage + 1)) })
                    let items = VillageLayout.compute(level: stage, buildingLevels: levels, leader: base,
                                                     landmark: appearance, relics: [], sceneWidth: width, metrics: art)
                    #expect(items.filter { if case .building = $0.kind { true } else { false } }.count == 6)
                    #expect(items.allSatisfy { $0.x >= 0 && $0.x + $0.width <= width })
                    #expect(zip(items, items.dropFirst()).allSatisfy { $0.x + $0.width <= $1.x })
                }
            }
        }
    }

    #if !DV_RELEASE
    @Test func studyCyclesAllEightLevelsWithoutMutatingGameProgress() throws {
        let options = DemoOptions(environment: ["DV_DEMO_LEVEL": "4", "DV_DEMO_RESEARCH_ART": "1", "DV_DEMO_RESEARCH_CYCLE": "1"])
        #expect(options.cyclesResearchArt)
        let village = try #require(options.village)
        let points = village.points
        let study = try #require(options.makeArt() as? ResearchArtStudy)
        for expected in 1...8 {
            #expect(study.level == expected)
            study.advance()
        }
        #expect(study.level == 1)
        #expect(village.points == points && village.level == 4)
        #expect(!DemoOptions(environment: ["DV_DEMO_RESEARCH_CYCLE": "1"]).cyclesResearchArt)
    }

    @MainActor @Test func artStudyReloadRebuildsTheVisibleBackdrop() throws {
        let study = ResearchArtStudy(art: AtlasArt(), level: 1)
        let view = VillageView(logicalSize: CGSize(width: 640, height: 360), pixelScale: 3, art: study)
        view.show(village: Village.demo(level: 4, leader: .mystic), groundInset: 4, sky: .day)
        let first = try #require(view.picture(scale: 1)?.render()?.dataProvider?.data) as Data
        study.advance()
        let stale = try #require(view.picture(scale: 1)?.render()?.dataProvider?.data) as Data
        #expect(first == stale)
        view.reloadArt()
        let updated = try #require(view.picture(scale: 1)?.render()?.dataProvider?.data) as Data
        #expect(updated != first)
    }
    #endif

    @Test func allThirtyRelicsLoadTheirDistinctNativePNGsWithinGradeLimits() throws {
        let art = AtlasArt()
        var pictures = Set<Data>()
        #expect(RelicCatalog.all.count == 30)
        for relic in RelicCatalog.all {
            let kind = PlacedKind.relic(id: relic.id)
            let image = art.image(for: kind, landmark: mysticHall)
            let url = ArtResources.rootURL.appendingPathComponent("meadow/cottage/relics/relic_\(relic.id).png")
            let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
            let png = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            let bytes = try #require(image.dataProvider?.data) as Data
            #expect(image.width == png.width && image.height == png.height, "\(relic.id)")
            #expect(bytes == png.dataProvider?.data as Data?, "\(relic.id) must come from its PNG")
            #expect(pictures.insert(bytes).inserted, "\(relic.id) must have a unique picture")
            #expect(art.width(of: kind, landmark: mysticHall) == png.width)
            let cap: (Int, Int)
            switch relic.grade {
            case .common: cap = (11, 12)
            case .rare: cap = (12, 16)
            case .epic: cap = (13, 20)
            case .legendary: cap = (13, 24)
            }
            #expect(image.width <= cap.0 && image.height <= cap.1, "\(relic.id)")
        }
        #expect(pictures.count == 30)
    }

    @Test(arguments: ["empty_box", "ancient_scroll", "endless_manuscript", "new_year_bell"])
    func namedRelicPNGsPrecedeGradeArtAndInvalidNamedArtYieldsToTheGrade(id: String) throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appendingPathComponent("meadow/cottage/relics")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let grades = ["empty_box": "common", "ancient_scroll": "rare",
                      "endless_manuscript": "epic", "new_year_bell": "legendary"]
        let gradeName = try #require(grades[id])
        let namedURL = directory.appendingPathComponent("relic_\(id).png")
        let gradeURL = directory.appendingPathComponent("relic_\(gradeName).png")
        let named = PixelCanvas(width: 3, height: 4), grade = PixelCanvas(width: 2, height: 3)
        named.rect(0, 0, 3, 4, Pal.marble)
        grade.rect(0, 0, 2, 3, Pal.gold)
        try write(named.image(), to: namedURL)
        try write(grade.image(), to: gradeURL)
        let kind = PlacedKind.relic(id: id)
        let preferred = AtlasArt(rootURL: root).image(for: kind, landmark: mysticHall)
        #expect(preferred.width == 3 && preferred.height == 4)
        try FileManager.default.removeItem(at: namedURL)
        let byGrade = AtlasArt(rootURL: root).image(for: kind, landmark: mysticHall)
        #expect(byGrade.width == 2 && byGrade.height == 3)
        try Data("not a PNG".utf8).write(to: namedURL)
        let afterBroken = AtlasArt(rootURL: root).image(for: kind, landmark: mysticHall)
        #expect(afterBroken.width == 2 && afterBroken.height == 3)
        for (width, height) in [(14, 24), (13, 25)] {
            let oversized = PixelCanvas(width: width, height: height)
            oversized.rect(0, 0, width, height, Pal.wood)
            try write(oversized.image(), to: namedURL)
            let result = AtlasArt(rootURL: root).image(for: kind, landmark: mysticHall)
            #expect(result.width == 2 && result.height == 3)
        }
    }

    @Test func absentUnknownAndInvalidRelicsKeepThePlaceholderAndTreesStayUnchanged() throws {
        let root = try temporaryArt()
        defer { try? FileManager.default.removeItem(at: root) }
        let fallback = PlaceholderArt(), art = AtlasArt(rootURL: root, fallback: fallback)
        for relic in RelicCatalog.all {
            let kind = PlacedKind.relic(id: relic.id)
            #expect(art.image(for: kind, landmark: mysticHall) === fallback.image(for: kind, landmark: mysticHall))
        }
        let directory = root.appendingPathComponent("meadow/cottage/relics")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let kind = PlacedKind.relic(id: "empty_box")
        let gradeURL = directory.appendingPathComponent("relic_common.png")
        let oversized = PixelCanvas(width: 13, height: 25)
        oversized.rect(0, 0, 13, 25, Pal.gold)
        try write(oversized.image(), to: gradeURL)
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: kind, landmark: mysticHall)
                === fallback.image(for: kind, landmark: mysticHall))
        try Data("not a PNG".utf8).write(to: gradeURL)
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: kind, landmark: mysticHall)
                === fallback.image(for: kind, landmark: mysticHall))
        let fixture = PixelCanvas(width: 2, height: 2)
        fixture.rect(0, 0, 2, 2, Pal.wood)
        try write(fixture.image(), to: gradeURL)
        try write(fixture.image(), to: directory.appendingPathComponent("relic_unknown.png"))
        let unknown = PlacedKind.relic(id: "unknown")
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: unknown, landmark: mysticHall)
                === fallback.image(for: unknown, landmark: mysticHall))
        let treeURL = root.appendingPathComponent("meadow/cottage/trees/tree_0.png")
        try FileManager.default.createDirectory(at: treeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try write(fixture.image(), to: treeURL)
        let tree = PlacedKind.tree(variant: 0)
        #expect(AtlasArt(rootURL: root, fallback: fallback).image(for: tree, landmark: mysticHall)
                === fallback.image(for: tree, landmark: mysticHall))
    }

    private func temporaryArt() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func write(_ image: CGImage, to url: URL) throws {
        let output = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        #expect(CGImageDestinationFinalize(output))
    }
}
