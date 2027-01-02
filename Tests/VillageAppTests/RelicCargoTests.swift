import CoreGraphics
import Testing
@testable import VillageCore
@testable import VillageApp

@Suite struct RelicCargoTests {
    private let art = AtlasArt()

    private func picture(_ id: String) -> CGImage {
        art.image(for: .relic(id: id), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
    }

    private func canvas(_ image: CGImage) -> PixelCanvas {
        let g = PixelCanvas(width: image.width, height: image.height)
        g.draw(image, x: 0, y: 0)
        return g
    }

    private func origin(_ image: CGImage, pulled: Bool, x: Double, facing: Int) -> (x: Int, y: Int) {
        RelicCargo.origin(image: image, pulled: pulled, residentX: x, facing: facing, residentWidth: 7,
                          heldHeight: 11, sceneWidth: 427)
    }

    @Test func eighteenAreHeldAndTwelvePulled() {
        let pulled = RelicCatalog.all.filter { RelicCargo.isPulled(picture($0.id)) }
        #expect(RelicCatalog.all.count == 30 && pulled.count == 12)
    }

    @Test func aCartCarriesTheWholeRelic() {
        let cart = canvas(art.relicCart)
        #expect(cart.width == 13 && cart.height == 5)
        for relic in RelicCatalog.all.map({ picture($0.id) }) where RelicCargo.isPulled(relic) {
            let source = canvas(relic)
            for facing in [1, -1] {
                let loaded = canvas(RelicCargo.cart(relic, on: art.relicCart, facing: facing))
                #expect(loaded.width == 13 && loaded.height == 5 + relic.height)
                let left = (13 - relic.width) / 2
                for y in 0..<relic.height { for x in 0..<relic.width {
                    #expect(loaded.color(left + x, 5 + y) == source.color(x, y))
                } }
                for y in 0..<5 { for x in 0..<13 {
                    #expect(loaded.color(x, y) == cart.color(facing > 0 ? x : 12 - x, y))
                } }
            }
        }
    }

    @Test func cargoStaysOnScreen() {
        for relic in RelicCatalog.all.map({ picture($0.id) }) {
            let pulled = RelicCargo.isPulled(relic)
            let image = pulled ? RelicCargo.cart(relic, on: art.relicCart, facing: 1) : relic
            for facing in [1, -1] { for x in [6.0, 421] {
                let at = origin(image, pulled: pulled, x: x, facing: facing)
                #expect(at.x >= 0 && at.x + image.width <= 427)
            } }
        }
    }

    @Test func heldRelicsRestOnTheHandsAndCartsFollow() {
        let mug = picture("monday_mug")
        #expect(origin(mug, pulled: false, x: 100, facing: 1) == (100 - mug.width / 2, 11))
        let bell = RelicCargo.cart(picture("new_year_bell"), on: art.relicCart, facing: 1)
        let behind = origin(bell, pulled: true, x: 100, facing: 1)
        #expect(behind.y == 0 && behind.x + bell.width <= 97)
        let other = origin(bell, pulled: true, x: 100, facing: -1)
        #expect(other.y == 0 && other.x >= 104)
    }

    @Test func anUnknownRelicStillHasAPicture() {
        let relic = picture("from_the_future")
        #expect(!RelicCargo.isPulled(relic))
        #expect(origin(relic, pulled: false, x: 100, facing: 1).y == 11)
    }

    @Test func theSurpriseIsSmall() {
        let mark = canvas(RelicCargo.surprise)
        #expect(mark.width == 3 && mark.height == 7)
        let edge: RGB = 0x4c463e, stroke: RGB = 0xffe9a8
        #expect((0..<7).map { mark.color(1, $0) } == [edge, stroke, edge, stroke, stroke, stroke, edge])
    }
}
