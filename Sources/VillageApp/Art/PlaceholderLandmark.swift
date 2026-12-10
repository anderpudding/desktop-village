import VillageCore

/// The building in the middle of the village: a plain wooden hall at stage 1, then a silhouette per `base`
/// with one decoration per accent. Always larger than any research building of its time.
enum PlaceholderLandmark {
    static let canvasSize = (width: 180, height: 120)
    private static let cx = 90

    /// Half-width and height of what was drawn, for placing accents.
    private struct Extent { var left: Int; var right: Int; var top: Int }

    static func draw(_ a: LandmarkAppearance, on g: PixelCanvas) {
        let s = min(max(a.stage, 1), 8)
        let accents = s == 1 ? [] : a.accents
        var e = extent(a.base, s)
        // Behind the body.
        if accents.contains(.tech) { chimneys(g, e, s) }
        plinth(g, e)
        switch s == 1 ? nil : a.base {
        case nil: woodenHall(g, s)
        case .art?: cathedral(g, s)
        case .history?: temple(g, s)
        case .music?: bellTower(g, s)
        case .tech?: clockTower(g, s)
        case .trade?: guildHall(g, s)
        case .mystic?: castle(g, s)
        }
        // In front of it.
        if accents.contains(.art) { for dx in [-11, 9] { g.stained(cx + dx, 3, 3, 5 + s / 2, seed: dx + 11) } }
        if accents.contains(.trade) {
            for i in 0..<13 {
                let c: RGB = (i / 2) % 2 == 0 ? Pal.category(.trade) : 0xf3e6d0
                g.rect(cx - 6 + i, 9, 1, 3, c); if (i / 2) % 2 == 0 { g.set(cx - 6 + i, 8, c) }
            }
            e.left -= 6
            g.crate(e.left, 0, 5); if s >= 4 { g.crate(e.left + 1, 5, 4) }
        }
        if accents.contains(.history) {
            for x in [e.left - 5, e.right + 1] { brazier(g, x, 6 + s) }
            e.left -= 6; e.right += 6
        }
        if accents.contains(.music) { bell(g, e.right + 2, s) }
        if accents.contains(.mystic) {
            let y = e.top + 3
            g.gable(cx - 2, y + 2, 5, 0xb98cf0, rise: 1.5)
            g.rect(cx - 2, y + 1, 5, 1, 0x9a6be0); g.rect(cx - 1, y, 3, 1, 0x7a4fc0)
            g.set(cx - 1, y + 3, 0xf0e0ff); g.set(cx - 5, y + 4, Pal.magic); g.set(cx + 5, y, Pal.magic)
        }
    }

    private static func extent(_ base: Category?, _ s: Int) -> Extent {
        // Measured by drawing, so the numbers cannot drift from the art.
        let probe = PixelCanvas(width: canvasSize.width, height: canvasSize.height)
        switch s == 1 ? nil : base {
        case nil: woodenHall(probe, s)
        case .art?: cathedral(probe, s)
        case .history?: temple(probe, s)
        case .music?: bellTower(probe, s)
        case .tech?: clockTower(probe, s)
        case .trade?: guildHall(probe, s)
        case .mystic?: castle(probe, s)
        }
        var e = Extent(left: cx, right: cx, top: 0)
        for y in 0..<probe.height {
            for x in 0..<probe.width where probe.color(x, y) != nil {
                e.left = min(e.left, x); e.right = max(e.right, x); e.top = max(e.top, y)
            }
        }
        return e
    }

    private static func plinth(_ g: PixelCanvas, _ e: Extent) {
        g.rect(e.left - 2, 0, e.right - e.left + 5, 1, 0xa89f8f)
    }

    // MARK: Accents

    private static func chimneys(_ g: PixelCanvas, _ e: Extent, _ s: Int) {
        let h = e.top * 6 / 10
        for (i, x) in [e.left - 2, e.right - 1].enumerated() {
            let hh = h - i * 4
            g.rect(x, 0, 4, hh, 0x5f646d); g.rect(x + 3, 0, 1, hh, 0x484c54); g.rect(x - 1, hh, 6, 2, 0xc98a55)
            g.rect(x, hh * 2 / 3, 4, 1, 0xc98a55)
        }
        g.gear(e.left - 1, 4 + s / 2, 2 + s / 4, 0xc98a55)
    }

    private static func brazier(_ g: PixelCanvas, _ x: Int, _ h: Int) {
        g.rect(x, 0, 4, 1, 0xb9b09c); g.rect(x + 1, 0, 2, h, Pal.marble); g.rect(x + 2, 0, 1, h, 0xc9c0ab)
        g.rect(x, h, 4, 1, 0xb9b09c); g.rect(x, h + 1, 4, 1, Pal.fire); g.rect(x + 1, h + 2, 2, 1, Pal.fire)
    }

    private static func bell(_ g: PixelCanvas, _ x: Int, _ s: Int) {
        let h = 8 + s / 2
        g.rect(x, 0, 1, h, Pal.wood); g.rect(x + 8, 0, 1, h, Pal.wood); g.gable(x - 1, h, 11, 0xd9473f, rise: 0.5)
        g.rect(x + 3, h - 4, 3, 3, Pal.gold); g.rect(x + 2, h - 5, 5, 1, Pal.gold); g.set(x + 4, h - 6, 0x9c7520)
    }

    // MARK: Bodies

    private static func woodenHall(_ g: PixelCanvas, _ s: Int) {
        let w = 24 + 4 * s, h = 8 + 2 * s, x = cx - w / 2
        let wood: RGB = 0xb0824f
        g.rect(x, 0, w, 2, 0x8f877a)
        g.rect(x, 2, w, h - 2, wood)
        for y in stride(from: 4, to: h, by: 2) { g.rect(x, y, w, 1, shade(wood, 0.86)) }
        for px in [x, x + w - 2] { g.rect(px, 0, 2, h, 0x7a4b2a) }
        let rh = g.gable(x - 2, h, w + 4, 0x8a5430, rise: 0.8)
        g.gable(x + 4, h, w - 8, wood, rise: 0.8)
        g.rect(cx - 1, h, 2, rh - 6, 0x7a4b2a); g.rect(x + 4, h, w - 8, 1, 0x7a4b2a)
        // Belfry.
        let ty = h + rh - 2
        g.rect(cx - 3, ty, 6, 5, 0x7a4b2a); g.rect(cx - 1, ty + 1, 2, 3, Pal.gold); g.gable(cx - 4, ty + 5, 8, 0x8a5430)
        g.door(cx, w: 6, h: 7)
        for wx in [x + 4, x + w - 7] { g.window(wx, 4, 3, 3); g.rect(wx + 1, 4, 1, 3, 0x7a4b2a) }
    }

    private static func cathedral(_ g: PixelCanvas, _ s: Int) {
        let n = 18 + 2 * s, h = 11 + 3 * s, pink = Pal.category(.art), deep: RGB = 0xa8456f
        let stone: RGB = 0xe9dfca, x = cx - n / 2
        // Aisles.
        let aw = 5 + s / 2, ah = h * 6 / 10
        let tw = s >= 7 ? 11 : 9, th = h + 5 + s * 3 / 2
        let towers = s >= 4
        let reach = towers ? n / 2 + tw - 3 : n / 2
        for side in [-1, 1] {
            let ax = side < 0 ? cx - reach - aw + 1 : cx + reach - 1
            g.bricks(ax, 0, aw, ah, stone)
            for row in 0..<(aw / 2 + 2) {
                let inset = row * 3 / 2
                g.rect(side < 0 ? ax + inset - 1 : ax, ah + row, aw + 1 - inset, 1, deep)
            }
            g.stained(ax + aw / 2 - 1, 4, 2, max(3, ah - 9), seed: side + 1)
        }
        if s >= 6 { g.rect(cx - 2, h, 4, n * 6 / 10 + 8, stone); g.cone(cx - 3, h + n * 6 / 10 + 8, 6, 8 + s, deep) }
        if towers {
            for tx in [cx - n / 2 - tw + 3, cx + n / 2 - 3] {
                g.bricks(tx, 0, tw, th, 0xdcd0b8)
                g.stained(tx + tw / 2 - 1, th - 10, 3, 6, seed: 2)
                g.stained(tx + tw / 2 - 1, 6, 3, 7, seed: 4)
                g.rect(tx - 1, th, tw + 2, 1, 0xb8ab8f)
                g.cone(tx - 1, th + 1, tw + 2, 11 + s, pink)
                g.rect(tx + tw / 2, th + 11 + s, 1, 3, Pal.gold)
            }
        }
        g.wall(x, 0, n, h, stone)
        let rh = g.gable(x - 1, h, n + 2, pink, rise: 1.15)
        g.gable(x + 2, h, n - 4, stone, rise: 1.15)
        g.rect(cx - 1, h + rh, 2, 3, Pal.gold)
        // Rose window.
        let r = min(2 + s / 2, 6), ry = h + 1
        g.disc(cx, ry, r + 1, 0x4a3a44)
        for dy in -r...r { for dx in -r...r where dx * dx + dy * dy <= r * r + r / 2 {
            g.set(cx + dx, ry + dy, Pal.glass[(abs(dx) + abs(dy)) % Pal.glass.count])
        } }
        let lh = min(h - r - 8, 4 + s)
        if lh >= 3 { for dx in stride(from: 6, to: n / 2 - 2, by: 5) { g.stained(cx - dx - 2, 4, 2, lh, seed: dx); g.stained(cx + dx, 4, 2, lh, seed: dx) } }
        g.rect(cx - 4, 0, 8, 8, shade(stone, 0.75)); g.rect(cx - 3, 8, 6, 1, shade(stone, 0.75))
        g.rect(cx - 3, 0, 6, 7, Pal.door); g.rect(cx - 2, 7, 4, 1, Pal.door); g.rect(cx, 0, 1, 7, shade(Pal.door, 0.6))
    }

    private static func temple(_ g: PixelCanvas, _ s: Int) {
        let blue = Pal.category(.history), shadow: RGB = 0xc4baa4, inside: RGB = 0x7d7566
        var y = 0
        func steps(_ w: Int, _ n: Int) {
            for i in 0..<n { g.rect(cx - w / 2 - (n - i) * 2, y, w + (n - i) * 4, 1, i % 2 == 0 ? shadow : Pal.marble); y += 1 }
        }
        func columns(_ w: Int, _ h: Int, spacing: Int) {
            let x = cx - w / 2
            g.rect(x + 1, y, w - 2, h, inside)
            var px = x
            while px + 3 <= x + w {
                g.rect(px, y, 3, h, Pal.marble); g.rect(px + 2, y, 1, h, shadow)
                g.rect(px - (px > x ? 1 : 0), y + h - 1, 4, 1, Pal.marble); px += spacing
            }
            g.rect(x + w - 3, y, 3, h, Pal.marble); g.rect(x + w - 1, y, 1, h, shadow)
            y += h
            g.rect(x - 1, y, w + 2, 1, shadow); g.rect(x - 1, y + 1, w + 2, 2, Pal.marble)
            for i in stride(from: 1, to: w, by: 4) { g.rect(x + i, y + 1, 2, 1, blue) }
            y += 3
        }
        let w = 28 + 4 * s
        steps(w, 2 + s / 3)
        let floor = y
        columns(w, 11 + s, spacing: 6)
        g.rect(cx - 4, floor, 8, 8, 0x4a3f35); g.rect(cx - 3, floor, 6, 7, Pal.lamp); g.rect(cx - 1, floor, 2, 7, Pal.door)
        if s >= 4 {   // second storey
            g.rect(cx - w / 2 + 3, y, w - 6, 1, shadow); y += 1
            columns(w - 14, 4 + s, spacing: 5)
        }
        let pw = (s >= 4 ? w - 14 : w) + 2
        if s >= 7 {
            let dw = pw - 12
            let mid = y
            y += g.gable(cx - pw / 2, y, pw, Pal.marble, rise: 0.3)
            g.rect(cx - dw / 2, mid + 2, dw, 9, Pal.marble)
            for i in stride(from: 1, to: dw, by: 4) { g.rect(cx - dw / 2 + i, mid + 3, 2, 6, inside) }
            g.rect(cx - dw / 2 - 1, mid + 11, dw + 2, 2, shadow)
            g.dome(cx - dw / 2, mid + 13, dw, dw / 2 + 1, blue)
            g.rect(cx - 1, mid + 14 + dw / 2, 2, 5, Pal.gold)
        } else {
            let rh = g.gable(cx - pw / 2, y, pw, Pal.marble, rise: 0.5)
            g.gable(cx - pw / 2 + 5, y + 1, pw - 10, blue, rise: 0.5)
            g.disc(cx, y + 3, s >= 4 ? 2 : 1, Pal.gold)
            g.rect(cx - 1, y + rh, 2, 2, Pal.gold)
        }
    }

    private static func bellTower(_ g: PixelCanvas, _ s: Int) {
        let w = 24 + 3 * s, h = 9 + 2 * s, x = cx - w / 2, red = Pal.category(.music), stone: RGB = 0xe6d8c0
        func tower(_ tx: Int, _ tw: Int, _ th: Int) {
            g.bricks(tx, 0, tw, th, stone)
            g.rect(tx - 1, th, tw + 2, 1, 0xb8a88c)
            let by = th - tw - 2
            g.rect(tx + 2, by, tw - 4, tw - 1, 0x3a2a30)
            let bw = tw - 6, bx = tx + 3
            g.rect(bx, by + 2, bw, 1, Pal.gold); g.rect(bx + (bw > 3 ? 1 : 0), by + 3, bw > 3 ? bw - 2 : bw, 3, Pal.gold)
            g.rect(tx + tw / 2, by + 1, 1, 1, 0x9c7520)
            g.cone(tx - 1, th + 1, tw + 2, tw + 4, red)
            g.rect(tx + tw / 2, th + tw + 5, 1, 2, Pal.gold)
            for yy in stride(from: 8, to: by - 5, by: 8) { g.window(tx + tw / 2 - 1, yy, 2, 4) }
        }
        // Organ pipes rise behind the hall front.
        let n = (w - 4) / 3
        g.rect(x + 1, h, w - 2, 6 + s, 0x7a2f2f)
        for i in 0..<n {
            let d = abs(Double(i) - Double(n - 1) / 2) / (Double(n) / 2)
            let ph = Int(Double(8 + 2 * s) * (1.15 - 0.75 * d)), px = x + (w - n * 3 + 1) / 2 + i * 3
            g.rect(px, h - 2, 2, ph, 0xe8b84a); g.rect(px + 1, h - 2, 1, ph, 0xb98a2c); g.rect(px, h + ph - 3, 2, 1, 0xfff2b0)
            g.rect(px, h + 1, 2, 1, 0x5a3d22)
        }
        g.wall(x, 0, w, h, stone)
        g.rect(x - 1, h - 1, w + 2, 2, red); g.rect(x - 1, h - 1, w + 2, 1, shade(red, 0.75))
        for dx in stride(from: 7, to: w / 2 - 2, by: 5) {
            for wx in [cx - dx - 2, cx + dx - 1] { g.window(wx, 4, 3, h - 9); g.set(wx + 1, h - 5, Pal.lamp) }
        }
        g.door(cx, w: 6, h: 7)
        let tw = 9 + s / 2
        tower(x - tw + 2, tw, h + 14 + 4 * s)
        if s >= 5 { tower(x + w - 2, tw - 2, h + 4 + 3 * s) }
    }

    private static func clockTower(_ g: PixelCanvas, _ s: Int) {
        let teal = Pal.category(.tech), copper: RGB = 0xc98a55, stone: RGB = 0xb2b6be
        let w = 24 + 4 * s, h = 6 + 2 * s, x = cx - w / 2
        if s >= 4 {
            for (i, px) in [x + 3, x + w - 6, x + 8].prefix(s >= 6 ? 3 : 2).enumerated() {
                let ph = h + 8 + s - i * 3
                g.rect(px, 0, 3, ph, 0x5f646d); g.rect(px + 2, 0, 1, ph, 0x484c54); g.rect(px, ph - 2, 3, 1, copper)
            }
        }
        g.bricks(x, 0, w, h, stone)
        g.hip(x - 1, h, w + 2, 4, teal, rise: 1)
        for wx in stride(from: x + 3, to: x + w - 3, by: 5) where abs(wx - cx) > 10 { g.rect(wx, h - 6, 2, 3, Pal.tealLight) }
        if s >= 5 { g.gear(x + 4, 3, 2, copper); g.gear(x + w - 5, 3, 2, copper) }
        // The tower.
        let tw = 14 + s, tx = cx - tw / 2, th = 14 + 4 * s, r = min(3 + s / 2, (tw - 4) / 2)
        g.bricks(tx, 0, tw, th, stone)
        for c in [tx, tx + tw - 2] { g.rect(c, 0, 2, th, 0x8f949e) }
        let hh = 2 * r + 6
        g.wall(tx - 2, th, tw + 4, hh, shade(stone, 1.08))
        g.rect(tx - 2, th, tw + 4, 1, copper); g.rect(tx - 3, th + hh, tw + 6, 2, copper)
        let fy = th + hh / 2
        g.disc(cx, fy, r + 1, copper); g.disc(cx, fy, r, Pal.clockFace)
        for (dx, dy) in [(0, r - 1), (0, 1 - r), (r - 1, 0), (1 - r, 0)] { g.set(cx + dx, fy + dy, 0x555a64) }
        g.rect(cx, fy, 1, r - 1, 0x2a2d34); g.rect(cx, fy, max(2, r - 2), 1, 0x2a2d34)
        g.cone(tx - 3, th + hh + 2, tw + 6, 8 + s * 3 / 2, teal)
        let top = th + hh + 10 + s * 3 / 2
        g.rect(cx, top - 1, 1, 5, 0x5f646d); g.set(cx, top + 4, 0xff6b4d)
        for yy in stride(from: 14, to: th - 5, by: 9) { g.rect(cx - 2, yy, 2, 4, Pal.tealLight); g.rect(cx + 1, yy, 2, 4, Pal.tealLight) }
        g.door(cx, w: 6, h: 8, 0x3a2a1a)
    }

    private static func guildHall(_ g: PixelCanvas, _ s: Int) {
        let w = 28 + 4 * s, h = 10 + 3 * s, x = cx - w / 2
        let cream: RGB = 0xf0dfb4, gold: RGB = 0xe3b73b, beam: RGB = 0x8e5f3a
        // Corner turrets.
        if s >= 4 {
            for tx in [x - 4, x + w - 5] {
                let th = h + 4 + s
                g.wall(tx, 0, 9, th, cream)
                g.rect(tx - 1, th, 11, 1, beam)
                g.dome(tx - 1, th + 1, 11, 7, gold); g.rect(tx + 4, th + 8, 1, 3, Pal.gold)
                for yy in stride(from: 5, to: th - 4, by: 7) { g.window(tx + 3, yy, 3, 3) }
            }
        }
        g.wall(x, 0, w, h, cream)
        g.hip(x - 2, h, w + 4, 6 + s / 2, gold, rise: 1.2)
        for yy in stride(from: 9, to: h - 2, by: 7) { g.rect(x, yy, w, 1, beam) }
        // Stepped gable in the middle.
        let gw = 18 + s
        var gy = 0, ww = gw
        g.wall(cx - gw / 2, 0, gw, h + 2, shade(cream, 1.05))
        gy = h + 2
        while ww > 5 {
            g.rect(cx - ww / 2, gy, ww, 3, shade(cream, 1.05)); g.rect(cx - ww / 2 - 1, gy + 3, ww + 2, 1, gold)
            g.rect(cx - ww / 2, gy + 3, ww, 1, shade(cream, 1.05)); g.rect(cx - ww / 2, gy + 3, 3, 1, gold); g.rect(cx - ww / 2 + ww - 3, gy + 3, 3, 1, gold)
            gy += 4; ww -= 6
        }
        g.rect(cx - 2, gy, 4, 1, gold)
        if s >= 6 {
            g.wall(cx - 5, gy, 10, 7, cream); g.window(cx - 3, gy + 2, 2, 3); g.window(cx + 1, gy + 2, 2, 3)
            g.rect(cx - 6, gy + 7, 12, 1, beam); g.dome(cx - 6, gy + 8, 12, 8, gold)
            g.rect(cx - 1, gy + 16, 2, 5, Pal.gold)
        } else { g.rect(cx - 1, gy + 1, 2, 3, Pal.gold) }
        // Coin.
        g.disc(cx, h + 3, 4, 0xb98a2c); g.disc(cx, h + 3, 3, Pal.gold); g.rect(cx, h + 2, 1, 3, 0xb98a2c)
        // Arcade and windows.
        for yy in stride(from: 11, to: h - 4, by: 7) {
            for wx in stride(from: cx + 4, to: x + w - 3, by: 5) { g.window(wx, yy, 3, 3); g.window(2 * cx - wx - 3, yy, 3, 3) }
        }
        for ax in stride(from: cx + 8, to: x + w - 5, by: 7) {
            for bx in [ax, 2 * cx - ax - 5] { g.rect(bx, 0, 5, 5, 0x4a2e1a); g.rect(bx + 1, 5, 3, 1, 0x4a2e1a); g.rect(bx + 2, 1, 1, 3, Pal.lamp) }
        }
        g.door(cx, w: 6, h: 7); g.rect(cx - 4, 7, 8, 1, gold)
    }

    private static func castle(_ g: PixelCanvas, _ s: Int) {
        let w = 30 + 5 * s, h = 8 + 3 * s / 2, x = cx - w / 2
        let stone: RGB = 0x7d6a9e, dark: RGB = 0x5a4878, roof = Pal.category(.mystic)
        func crenels(_ cxx: Int, _ y: Int, _ ww: Int) {
            for i in stride(from: 0, to: ww, by: 4) { g.rect(cxx + i, y, 2, 2, shade(stone, 1.1)) }
        }
        func tower(_ tx: Int, _ tw: Int, _ th: Int) {
            g.bricks(tx, 0, tw, th, shade(stone, 0.94))
            g.rect(tx - 1, th, tw + 2, 2, dark)
            g.cone(tx - 1, th + 2, tw + 2, tw + 3, roof)
            g.set(tx + tw / 2, th + tw + 5, Pal.gold)
            for yy in stride(from: h + 2, to: th - 4, by: 7) { g.rect(tx + tw / 2 - 1, yy, 2, 3, Pal.magic) }
        }
        // Observatory keep.
        let kw = 14 + s, kh = 15 + 5 * s, kx = cx - kw / 2
        g.bricks(kx, 0, kw, kh, stone)
        g.rect(kx - 2, kh, kw + 4, 2, dark); crenels(kx - 2, kh + 2, kw + 4)
        let dh = kw / 2 + 2
        g.dome(kx, kh + 2, kw, dh, 0xb4bace)
        g.rect(cx - 1, kh + 3, 3, dh - 1, 0x343950)
        for i in 0..<(4 + s / 2) { g.rect(cx + i, kh + 5 + i, 4, 2, i > 2 + s / 2 ? Pal.gold : 0x656b84) }
        for yy in stride(from: h + 3, to: kh - 4, by: 8) { g.rect(cx - 4, yy, 2, 4, Pal.magic); g.rect(cx + 3, yy, 2, 4, Pal.magic) }
        // Wall towers.
        if s >= 3 { tower(x + 3, 8, h + 6 + 2 * s); tower(x + w - 11, 8, h + 3 + s) }
        if s >= 6 { tower(x + w - 19, 7, h + 10 + 2 * s); tower(x + 12, 7, h + 2 + s) }
        g.bricks(x, 0, w, h, stone)
        crenels(x, h, w)
        for ex in [x - 2, x + w - 5] { g.bricks(ex, 0, 7, h + 4, shade(stone, 0.94)); crenels(ex, h + 4, 7); g.rect(ex + 3, h - 3, 1, 3, Pal.magic) }
        g.rect(cx - 6, 0, 12, 9, dark); g.rect(cx - 5, 9, 10, 1, dark)
        g.rect(cx - 4, 0, 8, 8, 0x2a1a3a); for i in stride(from: -3, to: 4, by: 3) { g.rect(cx + i, 0, 1, 8, 0x4a3a5a) }
    }
}
