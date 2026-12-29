import Foundation
import SwiftUI
import Testing
import VillageCore
import VillageResources
@testable import VillageApp

@Suite struct RelicBookTests {
    private func index(_ id: String) throws -> Int { try #require(RelicIndex.relics.firstIndex { $0.id == id }) }

    @Test func everyRelicHasOnePlace() {
        #expect(Set(RelicIndex.relics.map(\.id)) == Set(RelicCatalog.all.map(\.id)))
        #expect(RelicIndex.rows.flatMap { $0 } == Array(RelicIndex.relics.indices))
        #expect(RelicIndex.rows.allSatisfy { row in
            row.count <= RelicIndex.columns && Set(row.map { RelicIndex.relics[$0].grade }).count == 1
        })
    }

    @Test func opensAtANewRelicFirst() throws {
        let found: Set = ["empty_box", "monday_mug", "new_year_bell"]
        #expect(RelicIndex.opening(found: found, seen: ["empty_box"]) == (try index("monday_mug")))
        #expect(RelicIndex.opening(found: found, seen: ["empty_box", "monday_mug"]) == (try index("new_year_bell")))
        #expect(RelicIndex.opening(found: ["monday_mug"], seen: ["monday_mug"]) == (try index("monday_mug")))
        #expect(RelicIndex.opening(found: [], seen: []) == 0)
        #expect(RelicIndex.opening(found: ["from_a_later_version"], seen: []) == 0)
    }

    @Test func arrowsStayInTheBook() {
        let last = RelicIndex.relics.count - 1
        #expect(RelicIndex.move(from: 0, .left) == 0 && RelicIndex.move(from: 0, .up) == 0)
        #expect(RelicIndex.move(from: last, .right) == last && RelicIndex.move(from: last, .down) == last)
        #expect(RelicIndex.move(from: 0, .down) == 7 && RelicIndex.move(from: 7, .up) == 0)
        #expect(RelicIndex.move(from: 6, .right) == 7)
        for index in RelicIndex.relics.indices {
            for direction in [MoveCommandDirection.up, .down, .left, .right] {
                #expect(RelicIndex.relics.indices.contains(RelicIndex.move(from: index, direction)))
            }
        }
        // From the end of a long row to a shorter one.
        #expect(RelicIndex.move(from: 20, .down) == 22)
    }

    @Test(arguments: RelicCatalog.all.map(\.id))
    func anUnfoundRelicTellsOnlyItsGrade(id: String) throws {
        let relic = try #require(RelicCatalog.relic(id: id))
        let hidden = RelicEntry(relic, found: [], seen: [id])
        #expect(!hidden.isFound && !hidden.isNew && hidden.description == nil && hidden.story == nil)
        #expect(hidden.name == L10n.t(.relicUnknown))
        #expect(hidden.label == "\(L10n.t(.relicNotFoundYet)), \(relic.grade.localizedName)")
        let found = RelicEntry(relic, found: [id], seen: [])
        #expect(found.isNew && found.name == relic.localizedName && found.description == relic.localizedDescription)
        #expect(found.story != nil && found.story == relic.localizedStory)
        #expect(!RelicEntry(relic, found: [id], seen: [id]).isNew)
    }
}

@MainActor
@Suite struct VillageStyleTests {
    private let names = ["page", "wood", "cover", "fold", "edge", "state-ready", "state-pause", "state-warning"]

    @Test func everyPictureIsThere() throws {
        for dark in [false, true] {
            for name in names { #expect(UIArt.shared.image(VillagePalette(dark: dark).art(name)) != nil, "\(name)") }
        }
        for category in VillageApp.Category.allCases {
            let sign = try #require(UIArt.shared.image("ui/sign-\(category.rawValue)"))
            #expect(sign.width == 9 && sign.height == 10)
        }
    }

    @Test(arguments: [(24, 24), (25, 40), (254, 200), (440, 315)])
    func framesRepeatInsteadOfStretching(width: Int, height: Int) throws {
        let source = try #require(UIArt.shared.image("ui/page-light")), frame = try #require(UIArt.shared.frame("ui/page-light", width: width, height: height))
        #expect(frame.width == width && frame.height == height)
        func pixels(_ image: CGImage) -> PixelCanvas {
            let canvas = PixelCanvas(width: image.width, height: image.height)
            canvas.draw(image, x: 0, y: 0)
            return canvas
        }
        let a = pixels(source), b = pixels(frame)
        for y in 0..<12 {   // rows count from the bottom
            for x in 0..<12 {
                #expect(a.color(x, y) == b.color(x, y))
                #expect(a.color(31 - x, 31 - y) == b.color(width - 1 - x, height - 1 - y))
            }
        }
    }

    @Test func missingPicturesAndFontAreNoTrouble() {
        let nowhere = URL(fileURLWithPath: "/nowhere")
        let art = UIArt(directory: nowhere)
        #expect(art.image("ui/page-light") == nil)
        #expect(art.frame("ui/page-light", width: 100, height: 100) == nil)
        #expect(art.tiled("ui/edge-light", width: 100, height: 100) == nil)
        #expect(VillageFont.font(pixel: 2, in: nowhere) == nil)
    }

    @Test func theTitleFontComesWithItsLicense() throws {
        #expect(VillageFont.font(pixel: 2) != nil)
        let license = try String(contentsOf: ArtResources.fontsURL.appendingPathComponent("NeoDunggeunmo/LICENSE.txt"), encoding: .utf8)
        #expect(license.contains("SIL OPEN FONT LICENSE Version 1.1"))
    }
}
