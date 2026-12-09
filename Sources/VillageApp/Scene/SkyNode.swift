import CoreGraphics
import Foundation
import VillageCore

/// Sky, stars, sun or moon, clouds and the mountains on the horizon.
enum SkyPainter {
    private struct Look {
        var stops: [(at: Double, color: RGB)]   // 0 = horizon, 1 = top
        var far: RGB, farShade: RGB, cap: RGB, mid: RGB, near: RGB
        var starsPerKPixel: Double
        var cloud: RGB, cloudAlpha: Double, clouds: Int
    }

    private static func look(_ p: SkyPhase) -> Look {
        switch p {
        case .dawn:
            return Look(stops: [(0, 0xffe3bd), (0.18, 0xf9c3b0), (0.42, 0xd6a5c0), (0.7, 0x8f93c6), (1, 0x5a73ae)],
                        far: 0xa99ac0, farShade: 0x9386b2, cap: 0xe8cfd2, mid: 0x7a7aa0, near: 0x566a7c,
                        starsPerKPixel: 0.12, cloud: 0xffe2d6, cloudAlpha: 0.55, clouds: 4)
        case .day:
            return Look(stops: [(0, 0xe2f2f2), (0.25, 0xbfe0f0), (0.6, 0x86bfe6), (1, 0x4f95d6)],
                        far: 0x8fb0cc, farShade: 0x7b9dbd, cap: 0xf3f8fb, mid: 0x6f9d94, near: 0x4f8460,
                        starsPerKPixel: 0, cloud: 0xffffff, cloudAlpha: 0.8, clouds: 7)
        case .sunset:
            return Look(stops: [(0, 0xffc27a), (0.14, 0xf2925f), (0.34, 0xc9636a), (0.58, 0x76497c), (0.8, 0x3a3567), (1, 0x1d2148)],
                        far: 0x7a4a72, farShade: 0x653d66, cap: 0xb9687a, mid: 0x4f3760, near: 0x3a2d4e,
                        starsPerKPixel: 0.35, cloud: 0xf7a27c, cloudAlpha: 0.4, clouds: 5)
        case .night:
            return Look(stops: [(0, 0x49598f), (0.25, 0x2f3d73), (0.6, 0x182250), (1, 0x0a1030)],
                        far: 0x2c3768, farShade: 0x252e5a, cap: 0x55639a, mid: 0x1e264a, near: 0x161c38,
                        starsPerKPixel: 1.1, cloud: 0x3d4a80, cloudAlpha: 0.35, clouds: 3)
        }
    }

    static func draw(_ phase: SkyPhase, width w: Int, height h: Int) -> CGImage {
        let g = PixelCanvas(width: w, height: h)
        let look = look(phase)
        for y in 0..<h { g.rect(0, y, w, 1, color(look.stops, Double(y) / Double(max(1, h - 1)))) }

        // One sequence each, so the mountains stand still while the sky changes around them.
        var rng = SeededRNG(seed: 1)
        stars(g, look, &rng)
        sunOrMoon(g, phase)
        rng = SeededRNG(seed: 2)
        clouds(g, look, phase, &rng)
        rng = SeededRNG(seed: 3)
        mountains(g, look, &rng)
        return g.image()
    }

    private static func color(_ stops: [(at: Double, color: RGB)], _ t: Double) -> RGB {
        for (a, b) in zip(stops, stops.dropFirst()) where t <= b.at {
            return mix(a.color, b.color, (t - a.at) / (b.at - a.at))
        }
        return stops.last!.color
    }

    private static func stars(_ g: PixelCanvas, _ look: Look, _ rng: inout SeededRNG) {
        let n = Int(look.starsPerKPixel * Double(g.width * g.height) / 1000)
        for i in 0..<n {
            let x = Int.random(in: 0..<g.width, using: &rng)
            // Thicker toward the top.
            let t = Double.random(in: 0...1, using: &rng).squareRoot()
            let y = Int(Double(g.height) * (look.starsPerKPixel < 1 ? 0.5 + 0.5 * t : 0.25 + 0.75 * t))
            let a = Double.random(in: 0.25...0.9, using: &rng)
            g.blend(x, y, 0xffffff, a)
            if i % 23 == 0 {
                g.blend(x, y, 0xffffff, 1)
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { g.blend(x + dx, y + dy, 0xffffff, 0.35) }
            }
        }
    }

    private static func halo(_ g: PixelCanvas, _ cx: Int, _ cy: Int, _ radius: Int, _ c: RGB, _ strength: Double) {
        for dy in -radius...radius {
            for dx in -radius...radius {
                let d = (Double(dx * dx + dy * dy)).squareRoot() / Double(radius)
                if d < 1 { g.blend(cx + dx, cy + dy, c, strength * (1 - d) * (1 - d)) }
            }
        }
    }

    private static func sunOrMoon(_ g: PixelCanvas, _ phase: SkyPhase) {
        let w = g.width, h = g.height
        switch phase {
        case .dawn:
            let cx = w * 22 / 100, cy = h * 24 / 100
            halo(g, cx, cy, h / 3, 0xfff0c8, 0.7)
            g.disc(cx, cy, 9, 0xfff3d2)
        case .day:
            let cx = w * 18 / 100, cy = h * 78 / 100
            halo(g, cx, cy, h / 5, 0xfffbe0, 0.6)
            g.disc(cx, cy, 10, 0xfff6c8); g.disc(cx, cy, 8, 0xfffbe6)
        case .sunset:
            let cx = w * 74 / 100, cy = h * 25 / 100
            halo(g, cx, cy, h * 4 / 10, 0xffb46a, 0.75)
            g.disc(cx, cy, 13, 0xffd18a); g.disc(cx, cy, 11, 0xffe0a0)
        case .night:
            let cx = w * 78 / 100, cy = h * 74 / 100, r = 11
            halo(g, cx, cy, h / 4, 0xaebcf0, 0.35)
            g.disc(cx, cy, r, 0xeeeedd)
            for dy in -r...r { for dx in -r...r {   // shadowed limb
                let inDisc = dx * dx + dy * dy <= r * r + r / 2, inLit = (dx + 5) * (dx + 5) + (dy - 2) * (dy - 2) <= r * r + r / 2
                if inDisc && !inLit { g.blend(cx + dx, cy + dy, 0xb9bdd0, 0.75) }
            } }
            for (dx, dy, rr) in [(-4, 3, 2), (2, -4, 1), (-2, -5, 1), (-7, -1, 1), (1, 5, 1)] { g.disc(cx + dx, cy + dy, rr, 0xd6d6c4) }
        }
    }

    private static func clouds(_ g: PixelCanvas, _ look: Look, _ phase: SkyPhase, _ rng: inout SeededRNG) {
        let n = max(1, look.clouds * g.width / 600)
        let streaky = phase == .sunset || phase == .dawn || phase == .night
        for i in 0..<n {
            let cx = g.width * (2 * i + 1) / (2 * n) + Int.random(in: -30...30, using: &rng)
            let cy = Int(Double(g.height) * Double.random(in: streaky ? 0.36...0.7 : 0.45...0.85, using: &rng))
            let len = Int.random(in: 26...54, using: &rng)
            if streaky {
                for (row, f) in [(0, 1.0), (1, 0.62), (-1, 0.45)] {
                    let half = Int(Double(len) * f), off = Int.random(in: -12...12, using: &rng)
                    for x in -half...half {
                        let edge = 1 - abs(Double(x)) / Double(half + 1)
                        if edge > 0.12 { g.blend(cx + x + off, cy + row, look.cloud, look.cloudAlpha * min(1, edge * 2.5)) }
                    }
                }
            } else {
                var height = [Int](repeating: 0, count: len)
                for _ in 0..<5 {   // overlapping round bumps on a flat base
                    let r = Int.random(in: 4...9, using: &rng), bx = Int.random(in: r..<(len - r), using: &rng)
                    for dx in -r...r { height[bx + dx] = max(height[bx + dx], Int((Double(r * r - dx * dx)).squareRoot() * 0.8)) }
                }
                for x in 0..<len where height[x] > 0 {
                    for y in 0..<height[x] {
                        let c = y < 2 ? mix(look.cloud, 0xa9c8e0, 0.5) : look.cloud
                        g.blend(cx + x - len / 2, cy + y, c, look.cloudAlpha)
                    }
                }
            }
        }
    }

    private static func mountains(_ g: PixelCanvas, _ look: Look, _ rng: inout SeededRNG) {
        let w = g.width
        // Far range: overlapping peaks with uneven flanks, lit from the left, with bright caps.
        var peaks: [(x: Int, h: Int)] = []
        var x = -20
        while x < w + 60 {
            peaks.append((x, Int.random(in: 26...70, using: &rng)))
            x += Int.random(in: 22...58, using: &rng)
        }
        for p in peaks.sorted(by: { $0.h > $1.h }) {
            let far = mix(look.far, look.farShade, p.h > 50 ? 0 : 0.45)   // lower peaks are nearer and darker
            let dark = mix(look.farShade, shade(look.farShade, 0.9), p.h > 50 ? 0 : 0.7)
            var left = 0.0, right = 0.0, leftSlope = 0.8, rightSlope = 0.8, split = 0.0
            for row in 0..<p.h {
                if row % 5 == 0 {
                    leftSlope = .random(in: 0.5...1.7, using: &rng)
                    rightSlope = .random(in: 0.5...1.7, using: &rng)
                }
                left += leftSlope; right += rightSlope
                split = min(right, max(-left, split + .random(in: -0.7...1.1, using: &rng)))
                for xx in (p.x - Int(left))...(p.x + Int(right)) {
                    let lit = xx < p.x + Int(split)
                    // Ragged lower edge of the cap: three-pixel teeth.
                    let tooth = [0, 2, 1, 3, 0][((xx / 2) % 5 + 5) % 5]
                    let cap = p.h > 46 && row < p.h / 7 + tooth
                    g.set(xx, p.h - 1 - row, cap ? (lit ? look.cap : mix(look.cap, dark, 0.55)) : lit ? far : dark)
                }
            }
        }
        // Haze at their foot.
        for y in 0..<46 { for xx in 0..<w { g.blend(xx, y, color(look.stops, 0.1), 0.42 * (1 - Double(y) / 46)) } }

        ridge(g, base: 18, amplitude: 13, period: 70, color: look.mid, trees: false, &rng)
        ridge(g, base: 7, amplitude: 6, period: 46, color: look.near, trees: true, &rng)
    }

    /// Rolling hills from smoothed random heights.
    private static func ridge(_ g: PixelCanvas, base: Int, amplitude: Int, period: Int, color: RGB, trees: Bool, _ rng: inout SeededRNG) {
        let knots = (0...(g.width / period + 2)).map { _ in Double.random(in: 0...1, using: &rng) }
        for x in 0..<g.width {
            let u = Double(x) / Double(period), i = Int(u), f = u - Double(i)
            let s = f * f * (3 - 2 * f)
            let h = base + Int((knots[i] + (knots[i + 1] - knots[i]) * s) * Double(amplitude))
            g.rect(x, 0, 1, h, color)
            g.set(x, h - 1, shade(color, 1.1))
            if trees, x % 4 == 0, Int.random(in: 0..<3, using: &rng) > 0 {
                let th = Int.random(in: 4...8, using: &rng)
                g.cone(x - 2, h - 2, 5, th, shade(color, 0.93))
            }
        }
    }
}

/// Everything that does not move, flattened into one picture.
enum Backdrop {
    struct Content: Equatable {
        var width: Int
        var height: Int
        /// Row the feet stand on.
        var groundY: Int
        var sky: SkyPhase
        /// Empty when only the scenery shows.
        var items: [PlacedItem]
        var landmark: LandmarkAppearance
    }

    static func bake(_ c: Content, art: ArtProvider) -> CGImage {
        let out = PixelCanvas(width: c.width, height: c.height)
        let skyHeight = max(1, c.height - c.groundY)
        out.draw(art.sky(c.sky, size: CGSize(width: c.width, height: skyHeight)), x: 0, y: c.groundY)

        // Ground and village on their own layer, so the light of the hour falls on them but not on the sky.
        let front = PixelCanvas(width: c.width, height: min(c.height, c.groundY + 130))
        ground(front, c)
        for item in c.items {
            front.draw(art.image(for: item.kind, landmark: c.landmark), x: item.x, y: c.groundY)
        }
        if let hall = c.items.first(where: { $0.kind == .landmark }) {
            for x in [hall.x - 5, hall.x + hall.width + 2] { lampPost(front, x, c.groundY) }
        }
        var lights: [(Int, Int, RGB)] = []
        for y in 0..<front.height {
            for x in 0..<front.width {
                if let color = front.color(x, y), Pal.lights.contains(color) { lights.append((x, y, color)) }
            }
        }
        let light = HourLight.of(c.sky)
        front.mapColors(light.apply)
        out.draw(front.image(), x: 0, y: 0)

        if light.glow > 0 {
            let r = 6
            var sum = [Double](repeating: 0, count: c.width * front.height)
            var hue = [RGB](repeating: 0, count: sum.count)
            for (x, y, color) in lights {
                for yy in max(0, y - r)...min(front.height - 1, y + r) {
                    for xx in max(0, x - r)...min(c.width - 1, x + r) {
                        let d = Double((xx - x) * (xx - x) + (yy - y) * (yy - y)).squareRoot() / Double(r)
                        if d < 1 { sum[yy * c.width + xx] += (1 - d) * 0.1; hue[yy * c.width + xx] = color }
                    }
                }
            }
            for i in sum.indices where sum[i] > 0.02 {
                out.blend(i % c.width, i / c.width, hue[i], min(0.4, sum[i]) * light.glow)
            }
        }
        return out.image()
    }

    private static func ground(_ g: PixelCanvas, _ c: Content) {
        let w = g.width, y0 = c.groundY
        let grass: RGB = 0x4d7a42, dark: RGB = 0x3b5d3a, soil: RGB = 0x35513a
        for y in 0..<y0 {
            let depth = y0 - 1 - y
            g.rect(0, y, w, 1, depth < 2 ? 0x6fa055 : depth < 5 ? grass : mix(dark, soil, Double(depth - 5) / 30))
        }
        var rng = SeededRNG(seed: 77)
        for _ in 0..<(w * max(1, y0) / 40) {
            g.rect(Int.random(in: 0..<w, using: &rng), Int.random(in: 0..<max(1, y0 - 2), using: &rng), 2, 1, shade(dark, 0.88))
        }
        // Tufts, flowers and bushes in the open meadow.
        let left = c.items.map(\.x).min() ?? 0, right = c.items.map { $0.x + $0.width }.max() ?? 0
        var x = 3
        while x < w {
            let open = x < left - 10 || x > right + 10 || c.items.isEmpty
            switch Int.random(in: 0..<9, using: &rng) {
            case 0...3:
                g.set(x, y0, 0x6fa055); g.set(x + 1, y0 + 1, 0x6fa055); g.set(x + 2, y0, 0x6fa055)
            case 4:
                g.set(x, y0, 0x4d7a42); g.set(x, y0 + 1, [0xf2d7e0, 0xf2e08a, 0xd8c6f2][x % 3] as RGB)
            case 5 where open:
                let s = Int.random(in: 4...7, using: &rng)
                g.dome(x, y0, s * 2, s - 1, 0x4a7f4c)
                x += s
            default: break
            }
            x += Int.random(in: 5...13, using: &rng)
        }
        // Paving in front of the landmark.
        if let hall = c.items.first(where: { $0.kind == .landmark }) {
            let px = hall.x - 6, pw = hall.width + 12
            g.rect(px, y0 - 2, pw, 2, 0xb3aa98)
            for i in stride(from: 0, to: pw, by: 5) { g.set(px + i, y0 - 2, 0x938a7a); g.set(px + i + 2, y0 - 1, 0x9d9484) }
            g.rect(px + 1, y0 - 3, pw - 2, 1, 0x8a8172)
        }
    }

    private static func lampPost(_ g: PixelCanvas, _ x: Int, _ y: Int) {
        g.rect(x + 1, y, 1, 9, 0x3a3a44); g.rect(x, y + 9, 3, 2, Pal.lamp); g.rect(x, y + 11, 3, 1, 0x3a3a44)
    }
}

/// How the hour colours the ground, the buildings and the people.
struct HourLight {
    var tint: (Double, Double, Double)
    var glow: Double
    var lampsLit = true

    static func of(_ p: SkyPhase) -> HourLight {
        switch p {
        case .dawn: return HourLight(tint: (0.93, 0.84, 0.92), glow: 0.35)
        case .day: return HourLight(tint: (1, 1, 1), glow: 0, lampsLit: false)
        case .sunset: return HourLight(tint: (0.88, 0.72, 0.72), glow: 0.7)
        case .night: return HourLight(tint: (0.42, 0.47, 0.72), glow: 1)
        }
    }

    func apply(_ c: RGB) -> RGB {
        if c == Pal.lamp { return lampsLit ? c : 0xa8cbd8 }   // unlit glass by day
        if Pal.lights.contains(c) { return c }
        func ch(_ shift: UInt32, _ f: Double) -> UInt32 { UInt32(Double((c >> shift) & 0xff) * f) << shift }
        return ch(16, tint.0) | ch(8, tint.1) | ch(0, tint.2)
    }

    /// `image` as it looks at this hour, optionally facing the other way.
    func lit(_ image: CGImage, mirrored: Bool = false) -> CGImage {
        let g = PixelCanvas(width: image.width, height: image.height)
        g.draw(image, x: 0, y: 0, mirrored: mirrored)
        g.mapColors(apply)
        return g.image()
    }
}
