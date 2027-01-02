import CoreGraphics
import VillageCore

/// Stand-in art drawn by code, until the real sprites arrive behind the same protocol.
final class PlaceholderArt: ArtProvider {
    private struct Key: Hashable {
        var kind: PlacedKind
        var stage = 0
        var base: Category?
        var accents: [Category] = []
    }
    private var sprites: [Key: CGImage] = [:]
    private var villagers: [Int: [CGImage]] = [:]
    private var files: [Category: CGImage] = [:]
    private var bundles: [Category: CGImage] = [:]

    func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int {
        image(for: kind, landmark: landmark).width
    }

    func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage {
        var key = Key(kind: kind)
        if case .landmark = kind { key.stage = landmark.stage; key.base = landmark.base; key.accents = landmark.accents }
        if let cached = sprites[key] { return cached }
        let image = draw(kind, landmark)
        sprites[key] = image
        return image
    }

    func villagerFrames(shirt: Int) -> [CGImage] {
        let count = ArtSpec.shirtCount, n = ((shirt % count) + count) % count
        if let cached = villagers[n] { return cached }
        let frames = [drawVillager(n, stride: false), drawVillager(n, stride: true)]
        villagers[n] = frames
        return frames
    }

    func fileImage(_ c: Category, bundle: Bool) -> CGImage {
        if let cached = bundle ? bundles[c] : files[c] { return cached }
        let image = bundle ? drawBundle(c) : drawFile(c)
        if bundle { bundles[c] = image } else { files[c] = image }
        return image
    }

    func sky(_ p: SkyPhase, size: CGSize) -> CGImage {
        SkyPainter.draw(p, width: Int(size.width), height: Int(size.height))
    }

    func skyLayers(_ p: SkyPhase, size: CGSize) -> SkyLayers {
        SkyPainter.layers(p,width:Int(size.width),height:Int(size.height))
    }

    // MARK: Drawing

    private func draw(_ kind: PlacedKind, _ landmark: LandmarkAppearance) -> CGImage {
        switch kind {
        case .landmark:
            let size = PlaceholderLandmark.canvasSize
            let g = PixelCanvas(width: size.width, height: size.height)
            PlaceholderLandmark.draw(landmark, on: g)
            return g.cropped()
        case .building(let c, let level):
            let size = PlaceholderBuildings.canvasSize
            let g = PixelCanvas(width: size.width, height: size.height)
            PlaceholderBuildings.draw(c, level: level, on: g)
            return g.cropped()
        case .house(let variant, let tall): return drawHouse(variant, tall: tall)
        case .tree(let variant): return drawTree(variant)
        case .relic(let id): return drawRelic(id)
        }
    }

    private func drawHouse(_ variant: Int, tall: Bool) -> CGImage {
        let g = PixelCanvas(width: 20, height: 30)
        let v = abs(variant) % 3, x = 2, w = [11, 12, 10][v], h = tall ? 13 : 8
        let roofs: [RGB] = [0xa0543f, 0x5f7596, 0x7a8a4c], walls: [RGB] = [0xe8d8b8, 0xefe6d2, 0xd9c19a]
        g.rect(x + w - 4, h + 2, 2, 7, 0x7d6a5c)
        g.wall(x, 0, w, h, walls[v])
        if v == 2 { for i in stride(from: 0, to: w, by: 4) { g.rect(x + i, 0, 1, h, 0x8e5f3a) } }
        if tall { g.rect(x, 7, w, 1, shade(walls[v], 0.75)) }
        g.gable(x - 1, h, w + 2, roofs[v], rise: v == 1 ? 1 : 0.85)
        g.window(x + 2, 3, 2, 2)
        if tall { g.window(x + 2, 9, 2, 2); g.window(x + w - 4, 9, 2, 2) }
        g.door(x + w - 4, w: 3, h: 5)
        return g.cropped()
    }

    private func drawTree(_ variant: Int) -> CGImage {
        let g = PixelCanvas(width: 14, height: 24)
        switch abs(variant) % 3 {
        case 0:   // round
            g.rect(5, 0, 2, 6, 0x5a3d22)
            let c: RGB = 0x4f8f55
            g.disc(6, 9, 4, c)
            for (x, y) in [(4, 11), (5, 12), (4, 9), (6, 11)] { g.set(x, y, shade(c, 1.25)) }
            for (x, y) in [(8, 7), (9, 8), (7, 6), (9, 9)] { g.set(x, y, shade(c, 0.75)) }
        case 1:   // pine
            g.rect(5, 0, 1, 3, 0x5a3d22)
            let c: RGB = 0x35704a
            g.gable(1, 2, 9, c); g.gable(2, 6, 7, c); g.gable(3, 9, 5, c, rise: 1.5)
        default:  // fruit tree
            g.rect(4, 0, 1, 5, 0x6b4a2c)
            let c: RGB = 0x6a9a4a
            g.disc(4, 7, 3, c)
            g.set(3, 9, shade(c, 1.25)); g.set(6, 6, shade(c, 0.75))
            for (x, y) in [(3, 6), (5, 8), (6, 7)] { g.set(x, y, 0xe06a4a) }
        }
        return g.cropped()
    }

    /// Plinth and statue by grade; the ornament on top varies with the id.
    private func drawRelic(_ id: String) -> CGImage {
        let g = PixelCanvas(width: 24, height: 34)
        let grade = RelicGrade.ofRelic(id: id)
        // Not Swift's Hasher: that differs on every launch.
        let form = Int(id.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 } % (grade == .common ? 2 : 3))
        let cx = 12
        func ornament(_ y: Int, _ r: Int, _ c: RGB) {
            switch form {
            case 0:
                g.disc(cx, y + r, r, c)
            case 1:
                g.rect(cx - r, y, 2 * r + 1, 2 * r, c); g.rect(cx - r, y + 2 * r - 1, 2 * r + 1, 1, shade(c, 1.2))
            default:
                for i in 0...(2 * r) { let half = i <= r ? i : 2 * r - i; g.rect(cx - half, y + i, 2 * half + 1, 1, c) }
            }
            g.set(cx - 1, y + r, shade(c, 1.4)); g.set(cx + 1, y + r - 1, shade(c, 0.75))
        }
        switch grade {
        case .common:
            g.rect(cx - 3, 0, 7, 3, 0x8d8a86); g.rect(cx - 3, 2, 7, 1, 0xb0ada8); g.rect(cx + 3, 0, 1, 2, 0x74716d)
            ornament(3, 2, 0xc2a878)
        case .rare:
            g.rect(cx - 4, 0, 9, 2, 0x8a8f99); g.rect(cx - 2, 2, 5, 4, 0xa9adb6); g.rect(cx - 3, 6, 7, 1, 0xc9ccd2)
            ornament(7, 2, 0x5aa0e8)
        case .epic:
            g.rect(cx - 5, 0, 11, 2, 0x6b5a86); g.rect(cx - 3, 2, 7, 2, 0x8a75ac); g.rect(cx - 2, 4, 5, 7, 0xa88fd0)
            g.rect(cx - 2, 4, 1, 7, 0xc4aee8); g.rect(cx - 3, 11, 7, 1, Pal.gold)
            ornament(12, 2, 0xc06be8)
        case .legendary:
            g.rect(cx - 6, 0, 13, 2, 0x8f877a); g.rect(cx - 5, 2, 11, 2, Pal.marble); g.rect(cx - 3, 4, 7, 2, 0xd9cfb8)
            g.rect(cx - 2, 6, 5, 8, 0xe3b73b); g.rect(cx - 2, 6, 1, 8, 0xffe9a8); g.rect(cx + 2, 6, 1, 8, 0xb98a2c)
            for (dx, dy) in [(-4, 10), (-5, 12), (-5, 14), (4, 10), (5, 12), (5, 14)] { g.rect(cx + dx, dy, 1, 2, Pal.gold) }
            g.rect(cx - 3, 14, 7, 1, Pal.gold)
            ornament(15, 3, 0xffc93c)
        }
        return g.cropped()
    }

    private func drawVillager(_ n: Int, stride: Bool) -> CGImage {
        let g = PixelCanvas(width: 5, height: 9)
        let shirts: [RGB] = [0xc94f4f, 0x4f7fc9, 0xd9a441, 0x5aa36b, 0x9a6be0, 0xe07b39]
        let hairs: [RGB] = [0x3a2a20, 0x7a4b2a, 0x2b2b38, 0xb5763a, 0x8a3f2a, 0x5a4a3a]
        let skin: RGB = n % 2 == 0 ? 0xf1c9a0 : 0xd9a878, shirt = shirts[n], hair = hairs[n]
        let trousers: RGB = 0x3f3a4a
        if stride {
            g.set(0, 0, trousers); g.set(1, 1, trousers); g.set(3, 1, trousers); g.set(4, 0, trousers)
        } else {
            g.rect(1, 0, 1, 2, trousers); g.rect(3, 0, 1, 2, trousers)
        }
        g.rect(1, 2, 3, 3, shirt); g.rect(1, 2, 1, 3, shade(shirt, 0.8))
        g.set(stride ? 4 : 3, 3, skin)                         // hand
        g.rect(1, 5, 3, 3, skin); g.rect(1, 7, 3, 1, hair); g.rect(1, 6, 1, 2, hair)
        if n % 3 == 0 { g.rect(0, 7, 5, 1, hair); g.rect(1, 8, 3, 1, hair) } else if n % 3 == 1 { g.rect(1, 8, 2, 1, hair) }
        return g.image()
    }

    private func drawFile(_ c: Category) -> CGImage {
        let g = PixelCanvas(width: 5, height: 7), color = Pal.category(c)
        g.rect(0, 0, 5, 7, 0xfafafa)
        g.rect(0, 5, 5, 2, color)
        g.rect(4, 0, 1, 5, 0xd0d0d8)
        g.rect(1, 3, 3, 1, 0xb5b5c0); g.rect(1, 1, 2, 1, 0xb5b5c0)
        return g.image()
    }

    private func drawBundle(_ c: Category) -> CGImage {
        let g = PixelCanvas(width: 13, height: 11), color = Pal.category(c)
        g.disc(6, 6, 3, color); g.rect(3, 4, 7, 3, color); g.rect(5, 9, 3, 2, shade(color, 0.75)); g.rect(5, 9, 3, 1, 0xf3e6d0)
        g.rect(3, 5, 1, 2, shade(color, 1.25))
        Self.drawCart(g)
        return g.image()
    }

    static let relicCart: CGImage = {
        let g = PixelCanvas(width: 13, height: 5)
        drawCart(g)
        return g.image()
    }()

    private static func drawCart(_ g: PixelCanvas) {
        g.rect(1, 2, 11, 3, 0x9b6a3a); g.rect(1, 4, 11, 1, 0xb9864e); g.rect(12, 4, 1, 1, Pal.wood)
        for wx in [2, 8] { g.rect(wx, 0, 3, 3, 0x3a2a20); g.set(wx + 1, 1, 0x9b6a3a) }
    }
}
