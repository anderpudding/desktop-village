import CoreGraphics
import VillageCore

/// 0xRRGGBB, sRGB.
typealias RGB = UInt32

func shade(_ c: RGB, _ f: Double) -> RGB {
    func ch(_ shift: UInt32) -> UInt32 { UInt32(min(255, max(0, Double((c >> shift) & 0xff) * f))) << shift }
    return ch(16) | ch(8) | ch(0)
}

func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
    let t = min(1, max(0, t))
    func ch(_ shift: UInt32) -> UInt32 {
        let x = Double((a >> shift) & 0xff), y = Double((b >> shift) & 0xff)
        return UInt32((x + (y - x) * t).rounded()) << shift
    }
    return ch(16) | ch(8) | ch(0)
}

/// A small RGBA picture addressed in whole pixels, x to the right and y UP from the bottom row.
/// Drawing outside the picture is ignored.
final class PixelCanvas {
    let width: Int
    let height: Int
    private let ctx: CGContext
    /// Premultiplied 0xAARRGGBB, top row first.
    private let px: UnsafeMutablePointer<UInt32>
    /// Cloud tiles paint across their left/right seam before being repeated.
    var wrapsX = false

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        ctx = CGContext(data: nil, width: self.width, height: self.height, bitsPerComponent: 8,
                        bytesPerRow: self.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        px = ctx.data!.bindMemory(to: UInt32.self, capacity: self.width * self.height)
    }

    // MARK: Pixels

    /// Integer line with the same hard edges as every other pixel primitive.
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB) {
        var x = x0, y = y0
        let dx = abs(x1 - x0), dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1
        var error = dx + dy
        while true {
            set(x, y, c)
            if x == x1 && y == y1 { break }
            let twice = 2 * error
            if twice >= dy { error += dy; x += sx }
            if twice <= dx { error += dx; y += sy }
        }
    }

    private func index(_ x: Int, _ y: Int) -> Int? {
        let xx = wrapsX ? (x % width + width) % width : x
        return xx >= 0 && xx < width && y >= 0 && y < height ? (height - 1 - y) * width + xx : nil
    }

    /// The colour of an opaque pixel; nil when (partly) transparent or outside.
    func color(_ x: Int, _ y: Int) -> RGB? {
        guard let i = index(x, y), px[i] >> 24 == 255 else { return nil }
        return px[i] & 0xffffff
    }

    func set(_ x: Int, _ y: Int, _ c: RGB) {
        if let i = index(x, y) { px[i] = 0xff00_0000 | c }
    }

    func blend(_ x: Int, _ y: Int, _ c: RGB, _ alpha: Double) {
        guard let i = index(x, y) else { return }
        let a = min(1,max(0,alpha))
        if px[i] >> 24 == 255 { set(x, y, mix(px[i] & 0xffffff, c, a)); return }
        // Source-over into transparent cloud layers, retaining premultiplied channels.
        let under = px[i]
        func channel(_ shift: UInt32) -> UInt32 {
            UInt32((Double((c >> shift) & 255)*a + Double((under >> shift) & 255)*(1-a)).rounded()) << shift
        }
        let opacity = UInt32((255*a + Double(under >> 24)*(1-a)).rounded())
        px[i] = (opacity << 24) | channel(16) | channel(8) | channel(0)
    }

    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        guard w > 0, h > 0 else { return }
        for yy in max(0, y)..<max(max(0, y), min(height, y + h)) {
            for xx in max(0, x)..<max(max(0, x), min(width, x + w)) { set(xx, yy, c) }
        }
    }

    /// Changes every opaque pixel.
    func mapColors(_ f: (RGB) -> RGB) {
        for i in 0..<(width * height) where px[i] >> 24 == 255 {
            px[i] = 0xff00_0000 | (f(px[i] & 0xffffff) & 0xffffff)
        }
    }

    // MARK: Images

    func draw(_ image: CGImage, x: Int, y: Int, mirrored: Bool = false) {
        ctx.saveGState()
        ctx.translateBy(x: CGFloat(mirrored ? x + image.width : x), y: CGFloat(y))
        if mirrored { ctx.scaleBy(x: -1, y: 1) }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.restoreGState()
    }

    /// Call last: drawing after this is not supported.
    func image() -> CGImage { ctx.makeImage()! }

    /// Without the empty columns at the sides and the empty rows on top. The bottom row always stays.
    func cropped() -> CGImage {
        var minX = width, maxX = -1, top = 0
        for y in 0..<height {
            for x in 0..<width where color(x, y) != nil {
                minX = min(minX, x); maxX = max(maxX, x); top = max(top, y)
            }
        }
        guard maxX >= minX else { return image() }
        return image().cropping(to: CGRect(x: minX, y: height - 1 - top, width: maxX - minX + 1, height: top + 1))!
    }
}

// MARK: - Shapes

extension PixelCanvas {
    /// Roof triangle: every step up the rows get narrower; `rise` is rows per pixel of inset. Returns its height.
    @discardableResult
    func gable(_ x: Int, _ y: Int, _ w: Int, _ c: RGB, rise: Double = 1) -> Int {
        let light = shade(c, 1.18), dark = shade(c, 0.78)
        var row = 0
        while true {
            let inset = Int(Double(row) / rise)
            let ww = w - 2 * inset
            guard ww > 0 else { return row }
            rect(x + inset, y + row, ww, 1, row == 0 ? dark : c)
            if row > 0 {
                set(x + inset, y + row, light)
                if ww > 1 { set(x + inset + ww - 1, y + row, dark) }
            }
            row += 1
        }
    }

    /// Roof that stops at `h` rows with a flat top.
    func hip(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB, rise: Double = 1) {
        for row in 0..<max(0, h) {
            let inset = Int(Double(row) / rise)
            guard w - 2 * inset > 0 else { return }
            rect(x + inset, y + row, w - 2 * inset, 1, row == 0 ? shade(c, 0.78) : row == h - 1 ? shade(c, 1.18) : c)
        }
    }

    /// Pointed roof `h` rows high.
    func cone(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        gable(x, y, w, c, rise: max(0.1, Double(h) / (Double(w) / 2)))
    }

    /// Half an ellipse, lit from the left.
    func dome(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        for j in 0..<max(0, h) {
            let t = (Double(j) + 0.5) / Double(h)
            let half = Double(w) / 2 * (1 - t * t).squareRoot()
            let x0 = Int((Double(x) + Double(w) / 2 - half).rounded())
            let x1 = x + w - (x0 - x)
            for xx in x0..<max(x0, x1) {
                let u = Double(xx - x) / Double(max(1, w))
                set(xx, y + j, u < 0.3 ? shade(c, 1.15) : u > 0.72 ? shade(c, 0.78) : c)
            }
        }
    }

    func disc(_ cx: Int, _ cy: Int, _ r: Int, _ c: RGB) {
        for dy in -r...r { for dx in -r...r where dx * dx + dy * dy <= r * r + r / 2 { set(cx + dx, cy + dy, c) } }
    }

    /// Wall lit from the left, with a shadow under the eaves and at the foot.
    func wall(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        rect(x, y, w, h, c)
        rect(x + w - 1, y, 1, h, shade(c, 0.82))
        if w > 6 { rect(x + w - 2, y, 1, h, shade(c, 0.92)) }
        rect(x, y, 1, h, shade(c, 1.08))
        rect(x, y + h - 1, w, 1, shade(c, 0.72))
        rect(x, y, w, 1, shade(c, 0.8))
    }

    func planks(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        wall(x, y, w, h, c)
        for i in stride(from: 2, to: w - 1, by: 3) { rect(x + i, y, 1, h - 1, shade(c, 0.84)) }
    }

    func bricks(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        wall(x, y, w, h, c)
        for yy in stride(from: 2, to: h - 1, by: 3) {
            for xx in stride(from: 1 + (yy / 3 % 2) * 2, to: w - 1, by: 4) { set(x + xx, y + yy, shade(c, 0.86)) }
        }
    }

    func window(_ x: Int, _ y: Int, _ w: Int = 2, _ h: Int = 3, _ glow: RGB = Pal.lamp) {
        rect(x, y, w, h, glow)
        rect(x, y - 1, w, 1, shade(0x8a7a66, 0.8))
    }

    /// Centred on `cx`.
    func door(_ cx: Int, w: Int = 4, h: Int = 6, _ c: RGB = Pal.door) {
        let x = cx - w / 2
        rect(x - 1, 0, w + 2, h + 1, shade(c, 1.6))
        rect(x, 0, w, h, c)
        set(x + w - 2, h / 2, Pal.gold)
    }

    /// Tall coloured-glass window.
    func stained(_ x: Int, _ y: Int, _ w: Int, _ h: Int, seed: Int = 0) {
        rect(x - 1, y - 1, w + 2, h + 2, 0x4a3a44)
        for yy in 0..<h { for xx in 0..<w { set(x + xx, y + yy, Pal.glass[(xx + yy / 2 + seed) % Pal.glass.count]) } }
    }

    func gear(_ cx: Int, _ cy: Int, _ r: Int, _ c: RGB) {
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { set(cx + dx * (r + 1), cy + dy * (r + 1), c) }
        for (dx, dy) in [(1, 1), (-1, 1), (1, -1), (-1, -1)] { set(cx + dx * r, cy + dy * r, c) }
        disc(cx, cy, r, c)
        disc(cx, cy, r / 2, shade(c, 0.6))
    }

    func crate(_ x: Int, _ y: Int, _ s: Int = 4) {
        rect(x, y, s, s, 0xc08a45)
        rect(x, y + s - 1, s, 1, 0xdcaa5e)
        rect(x, y, s, 1, 0x8e5f3a)
        set(x + s / 2, y + s / 2, 0x8e5f3a)
    }

    func statue(_ x: Int, _ y: Int) {
        rect(x, y, 4, 3, 0x9b968c); rect(x, y + 2, 4, 1, 0xb9b4a8)
        rect(x + 1, y + 3, 2, 5, 0xd8d4ca); rect(x + 1, y + 8, 2, 2, 0xeceae2); set(x + 3, y + 6, 0xd8d4ca)
    }
}

/// Colours used by more than one sprite.
enum Pal {
    // Colours that stay bright at night. Any pixel of exactly this colour counts as a light.
    static let lamp: RGB = 0xffd76a
    static let fire: RGB = 0xf29b38
    static let tealLight: RGB = 0x5ef2d6
    static let magic: RGB = 0xff78f0
    static let clockFace: RGB = 0xfff1c8
    static let lights: Set<RGB> = Set([lamp, fire, tealLight, magic, clockFace] + glass)

    static let door: RGB = 0x4a2e1a
    static let wood: RGB = 0x7a4b2a
    static let gold: RGB = 0xf2c14e
    static let marble: RGB = 0xece5d6
    static let glass: [RGB] = [0xff6b6b, 0xffd166, 0x3fc79a, 0x4cb4e8, 0xb06fe0]

    static func category(_ c: Category) -> RGB {
        switch c {
        case .art: return 0xe0679a
        case .history: return 0x6d86b8
        case .music: return 0xd9473f
        case .tech: return 0x36b59e
        case .trade: return 0xd6a93a
        case .mystic: return 0x9a6be0
        }
    }
}
