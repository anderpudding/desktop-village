import VillageCore

/// The six research buildings, levels 1...8. Each draws into a roomy canvas from x = `ox`, standing on y = 0;
/// the caller crops the result.
enum PlaceholderBuildings {
    static let canvasSize = (width: 110, height: 80)
    private static let ox = 30

    static func draw(_ c: Category, level: Int, on g: PixelCanvas) {
        let lv = min(max(level, 1), 8)
        switch c {
        case .art: art(g, lv)
        case .history: history(g, lv)
        case .music: music(g, lv)
        case .tech: tech(g, lv)
        case .trade: trade(g, lv)
        case .mystic: mystic(g, lv)
        }
    }

    // MARK: Art: easel hut -> galleries -> domed museum

    private static func art(_ g: PixelCanvas, _ lv: Int) {
        let x = ox, pink = Pal.category(.art), cream: RGB = 0xf1e3c6
        let w = [12, 14, 16, 20, 24, 26, 26, 28][lv - 1], h = [6, 8, 9, 10, 12, 13, 14, 16][lv - 1]
        let cx = x + w / 2
        if lv >= 7 {
            for sx in [x - 7, x + w - 1] {
                g.wall(sx, 0, 8, h - 4, cream)
                g.dome(sx, h - 4, 8, 4, pink)
                g.set(sx + 4, h, Pal.gold)
                g.window(sx + 3, 4)
            }
        }
        g.wall(x, 0, w, h, cream)
        if lv <= 4 {
            let rise = lv <= 2 ? 1.0 : 0.8
            g.gable(x - 1, h, w + 2, pink, rise: rise)
            if lv >= 3 { for i in 0..<3 { g.rect(cx - 3 + i, h + 2 + i, 4 - i, 1, 0x9fd3e8) } }   // skylight
        } else {
            g.rect(x - 1, h, w + 2, 2, 0xd6c4a0)
            if lv == 5 {
                g.gable(x + 3, h + 2, w - 6, pink, rise: 0.7)
            } else {
                let dw = w * 6 / 10, dx = cx - dw / 2
                g.wall(dx, h + 2, dw, 3, cream)
                g.dome(dx - 1, h + 5, dw + 2, dw / 2, pink)
                g.rect(cx - 1, h + 5 + dw / 2, 2, 3, Pal.gold)
            }
        }
        // Paintings along the wall.
        if lv >= 3 {
            var i = 0
            for wx in stride(from: x + 2, to: x + w - 3, by: 4) where abs(wx + 1 - cx) > 4 {
                g.stained(wx, 4, 2, min(4, h - 7), seed: i); i += 2
            }
        } else {
            g.window(x + 2, 3, 2, 2)
        }
        g.door(cx, w: lv >= 5 ? 4 : 3, h: min(6, h - 2))
        if lv >= 5 { g.rect(x + 1, h - 2, w - 2, 1, pink) }
        if lv <= 5 { easel(g, x + w + 2) }
        if lv >= 6 {
            g.statue(lv >= 7 ? x + w + 7 : x + w + 1, 0)
            if lv == 6 { g.rect(x - 5, 0, 4, 3, 0x4f8f55) }
        }
        if lv == 8 { g.rect(x, h + 2, 3, 2, Pal.gold); g.rect(x + w - 3, h + 2, 3, 2, Pal.gold) }
    }

    private static func easel(_ g: PixelCanvas, _ x: Int) {
        g.rect(x, 0, 1, 2, Pal.wood); g.rect(x + 4, 0, 1, 2, Pal.wood); g.rect(x + 2, 6, 1, 2, Pal.wood)
        g.rect(x, 2, 5, 4, 0xfbf7ec)
        g.set(x + 1, 3, 0x4cb4e8); g.set(x + 2, 4, 0xe0679a); g.set(x + 3, 3, 0x3fc79a)
        g.rect(x, 1, 5, 1, Pal.wood)
    }

    // MARK: History: campfire -> tent -> stone archive -> great library

    private static func history(_ g: PixelCanvas, _ lv: Int) {
        let x = ox, blue = Pal.category(.history), stone: RGB = 0xd9d2c2
        if lv == 1 {
            g.rect(x, 0, 4, 8, 0x8d93a3); g.rect(x, 8, 3, 1, 0x8d93a3); g.rect(x + 3, 0, 1, 8, 0x747a8a)
            g.rect(x + 1, 5, 2, 1, blue); g.rect(x + 1, 3, 2, 1, blue)
            g.rect(x + 6, 0, 6, 1, 0x5a3d22); g.rect(x + 7, 1, 4, 2, Pal.fire); g.rect(x + 8, 3, 2, 1, Pal.fire)
            g.rect(x + 8, 1, 2, 1, Pal.lamp)
            g.rect(x + 13, 0, 4, 2, Pal.wood); g.set(x + 13, 1, 0x9b6a3a)
            return
        }
        if lv == 2 {
            g.gable(x, 0, 18, 0xd8ccb0, rise: 1.2)
            g.gable(x + 5, 0, 8, blue, rise: 1.2)
            g.gable(x + 7, 0, 4, 0x3a2a20, rise: 1.5)
            g.rect(x + 8, 9, 2, 3, Pal.wood)
            g.crate(x + 19, 0, 3)
            return
        }
        let w = [0, 0, 16, 20, 24, 28, 30, 34][lv - 1], h = [0, 0, 8, 9, 11, 12, 14, 16][lv - 1]
        let cx = x + w / 2
        if lv >= 6 {
            let th = 8 + (lv - 6) * 3, ty = h + 4
            g.bricks(cx - 4, ty, 8, th, stone)
            g.window(cx - 1, ty + th - 5, 2, 3)
            g.gable(cx - 5, ty + th, 10, blue, rise: 1.4)
        }
        if lv == 8 {
            for sx in [x - 5, x + w] {
                g.bricks(sx, 0, 5, h - 4, stone)
                g.hip(sx - 1, h - 4, 7, 3, blue)
                g.window(sx + 2, 4, 2, 4)
            }
        }
        g.bricks(x, 0, w, h, stone)
        if lv >= 4 {
            for i in stride(from: 1, to: w - 1, by: 4) where abs(x + i - cx) > 3 {
                g.rect(x + i, 1, 1, h - 2, 0xb4ab97); g.rect(x + i + 1, 1, 1, h - 2, 0xf0ebdf)
            }
        }
        g.gable(x - 1, h, w + 2, blue, rise: lv == 3 ? 0.9 : 0.45)
        for i in stride(from: 3, to: w - 3, by: 4) where abs(x + i - cx) > 3 {
            g.window(x + i, h - 5, 2, 2)
        }
        g.door(cx, w: 4, h: min(6, h - 2), 0x5a3d22)
        if lv >= 5 { g.rect(x - 1, 0, w + 2, 1, 0xbfb6a2) }
    }

    // MARK: Music: busker's corner -> striped tents -> concert halls

    private static func music(_ g: PixelCanvas, _ lv: Int) {
        let x = ox, red = Pal.category(.music), cream: RGB = 0xf3e6d0
        if lv == 1 {
            g.planks(x, 0, 13, 3, 0x9b6a3a)
            g.rect(x + 1, 3, 5, 4, red); g.rect(x + 1, 6, 5, 1, cream); g.rect(x + 1, 3, 5, 1, shade(red, 0.7))
            g.rect(x + 11, 3, 1, 7, Pal.wood); g.rect(x + 9, 9, 3, 1, Pal.wood); g.rect(x + 8, 7, 2, 2, Pal.lamp)
            return
        }
        if lv <= 3 {
            let w = lv == 2 ? 17 : 23, wallH = lv == 2 ? 5 : 6, roofH = lv == 2 ? 7 : 10
            let stripe: (Int) -> RGB = { ($0 / 2) % 2 == 0 ? red : cream }
            for i in 0..<w { g.rect(x + i, 0, 1, wallH, i == w - 1 ? shade(stripe(i), 0.8) : stripe(i)) }
            for row in 0..<roofH {
                let t = Double(row) / Double(roofH)
                let half = max(1, Int(((1 - t) * (1 - t) * 0.85 + (1 - t) * 0.15) * Double(w + 4) / 2))
                for xx in -half...half {
                    let k = Int(Double(xx) / Double(half) * 4.49 + 10)
                    g.set(x + w / 2 + xx, wallH + row, k % 2 == 0 ? red : shade(cream, row == 0 ? 0.85 : 1))
                }
            }
            g.rect(x + w / 2, wallH + roofH, 1, 2, Pal.gold)
            g.rect(x + w / 2 - 2, 0, 5, wallH, 0x2b1b1b)
            g.rect(x + w / 2 - 1, 0, 3, wallH - 1, 0x5a3030)
            g.set(x + w / 2, 2, Pal.lamp)
            return
        }
        let w = [0, 0, 0, 22, 24, 28, 28, 30][lv - 1], h = [0, 0, 0, 10, 11, 12, 13, 15][lv - 1]
        let rh = [0, 0, 0, 6, 8, 9, 12, 13][lv - 1], cx = x + w / 2
        if lv >= 7 {
            for sx in [x - 6, x + w - 1] {
                g.wall(sx, 0, 7, h - 3, 0xb06a5c)
                g.dome(sx, h - 3, 7, 4, red)
                g.window(sx + 2, 4)
                g.set(sx + 3, h + 1, Pal.gold)
            }
        }
        g.wall(x, 0, w, h, 0xb06a5c)
        g.dome(x - 1, h, w + 2, rh, lv == 8 ? 0xe0b040 : red)
        if lv >= 6 {
            let rib = lv == 8 ? red : Pal.gold
            for (k, dx) in [-w / 3, 0, w / 3].enumerated() {
                for j in 0..<(k == 1 ? rh : rh - 3) { g.set(cx + dx * (rh - j / 2) / rh, h + j, rib) }
            }
        }
        g.rect(cx - 1, h + rh, 2, 2, Pal.gold)
        for i in 0..<w { g.set(x + i, h - 2, i % 2 == 0 ? Pal.lamp : 0x6b2a2a) }
        g.rect(cx - 5, 0, 10, 7, cream); g.rect(cx - 4, 7, 8, 1, cream)
        g.rect(cx - 3, 0, 6, 5, 0x3a1f1f); g.rect(cx - 2, 5, 4, 1, 0x3a1f1f)
        g.rect(cx - 3, 0, 1, 5, red); g.rect(cx + 2, 0, 1, 5, red)
        for wx in stride(from: x + 2, to: x + w - 3, by: 4) where abs(wx + 1 - cx) > 6 { g.window(wx, 3, 2, 4) }
    }

    // MARK: Tech: forge -> workshops -> saw-tooth factory -> steam institute

    private static func tech(_ g: PixelCanvas, _ lv: Int) {
        let x = ox, teal = Pal.category(.tech), metal: RGB = 0x5f646d
        if lv == 1 {
            g.bricks(x, 0, 8, 5, 0x8a8f99); g.rect(x + 2, 5, 4, 2, 0x7d828c); g.rect(x + 3, 7, 2, 3, metal)
            g.rect(x + 2, 0, 4, 3, 0x2a2420); g.rect(x + 2, 0, 4, 1, Pal.fire); g.rect(x + 3, 1, 2, 1, Pal.fire)
            g.rect(x + 11, 0, 3, 2, 0x3d4048); g.rect(x + 10, 2, 6, 2, 0x555a64); g.set(x + 10, 3, teal)
            return
        }
        let w = [0, 14, 16, 20, 24, 26, 28, 30][lv - 1], h = [0, 7, 8, 9, 10, 11, 12, 13][lv - 1]
        let cx = x + w / 2
        // Chimneys, behind.
        let chimneys = [0, 1, 1, 2, 2, 2, 3, 3][lv - 1]
        for i in 0..<chimneys {
            let px = x + w - 5 - i * 6, ph = h + 7 + lv - i * 2
            g.rect(px, 0, 3, ph, metal); g.rect(px + 2, 0, 1, ph, shade(metal, 0.75)); g.rect(px, ph - 2, 3, 1, 0xa9563a)
        }
        // Machine tower, behind on the left.
        var left = x
        if lv >= 6 {
            let tw = 9, th = h + 6 + (lv - 6) * 4
            left = x - 7
            g.bricks(left, 0, tw, th, 0x8f949e)
            g.rect(left - 1, th, tw + 2, 2, 0xc98a55)
            g.dome(left, th + 2, tw, 5, teal)
            g.rect(left + 4, th + 7, 1, 3, metal); g.set(left + 4, th + 10, Pal.tealLight)
            for yy in stride(from: 6, to: th - 8, by: 5) { g.rect(left + 2, yy, 2, 2, Pal.tealLight) }
            if lv >= 7 { g.gear(left + 4, th - 5, 3, 0xc98a55) }
        }
        g.bricks(x, 0, w, h, 0x9a9fa9)
        if lv <= 3 {
            for row in 0..<(lv == 2 ? 4 : 5) { g.rect(x - 1 + row * 2, h + row, w + 2 - row * 2, 1, row == 0 ? shade(teal, 0.75) : teal) }
        } else {
            let teeth = w / 7, tw = w / teeth
            for t in 0..<teeth {
                let tx = x + t * tw, last = t == teeth - 1 ? x + w - tx : tw
                for row in 0..<5 { g.rect(tx, h + row, max(1, last - row * last / 5), 1, row == 0 ? shade(teal, 0.75) : teal) }
                g.rect(tx, h + 1, 1, 4, 0xc9f5ea)
            }
        }
        if lv == 2 {
            g.rect(x + 2, 0, 7, 5, 0x2a2420); g.rect(x + 4, 0, 3, 2, Pal.fire)
        } else {
            g.door(cx, w: 4, h: 6, 0x3a2a1a)
            for wx in stride(from: x + 2, to: x + w - 3, by: 4) where abs(wx + 1 - cx) > 4 { g.rect(wx, h - 5, 2, 2, Pal.tealLight) }
        }
        if lv >= 4 && lv < 7 { g.gear(x + w - 4, 3, 2, 0xc98a55) }
        if lv == 8 {   // boiler
            let bx = x + w
            g.rect(bx, 0, 9, 9, 0xc98a55); g.rect(bx + 8, 0, 1, 9, 0x9c6538); g.dome(bx, 9, 9, 4, 0xc98a55)
            for i in stride(from: 1, to: 9, by: 2) { g.set(bx + i, 7, 0x8a5a32) }
            g.disc(bx + 4, 4, 1, Pal.fire)
            g.rect(bx - 2, h + 1, 2, 2, 0xc98a55); g.rect(bx - 1, 10, 3, 2, 0xc98a55)
        }
    }

    // MARK: Trade: crates -> stall -> warehouse -> merchants' hall

    private static func awning(_ g: PixelCanvas, _ x: Int, _ y: Int, _ w: Int) {
        for i in 0..<w {
            let c: RGB = (i / 2) % 2 == 0 ? Pal.category(.trade) : 0xf3e6d0
            g.rect(x + i, y, 1, 3, c)
            if (i / 2) % 2 == 0 { g.set(x + i, y - 1, shade(c, 0.85)) }
            g.set(x + i, y + 2, shade(c, 1.1))
        }
    }

    private static func stall(_ g: PixelCanvas, _ x: Int, _ w: Int) {
        g.rect(x, 0, 1, 8, Pal.wood); g.rect(x + w - 1, 0, 1, 8, Pal.wood)
        g.rect(x + 1, 0, w - 2, 4, 0x8e5f3a); g.rect(x, 4, w, 1, 0xb07c4c)
        for (i, c) in [RGB(0xd9473f), 0x4f8f55, 0xf2c14e].enumerated() where 2 + i * 3 < w - 2 { g.rect(x + 2 + i * 3, 5, 2, 1, c) }
        awning(g, x - 1, 8, w + 2)
    }

    private static func trade(_ g: PixelCanvas, _ lv: Int) {
        let x = ox
        if lv == 1 {
            g.crate(x, 0, 5); g.crate(x + 6, 0, 5); g.crate(x + 3, 5, 4)
            g.rect(x + 12, 0, 4, 5, 0x8e5f3a); g.rect(x + 12, 1, 4, 1, 0x555a64); g.rect(x + 12, 3, 4, 1, 0x555a64); g.rect(x + 12, 5, 4, 1, Pal.gold)
            return
        }
        if lv == 2 { stall(g, x, 14); g.crate(x + 16, 0, 4); return }
        let w = [0, 0, 17, 20, 22, 24, 26, 27][lv - 1], h = [0, 0, 9, 10, 13, 14, 16, 19][lv - 1]
        let cx = x + w / 2, plank: RGB = 0xb07c4c
        // Crane, behind on the left.
        if lv >= 6 {
            let kh = h + 12
            g.rect(x - 4, 0, 2, kh, 0x5a4632); g.rect(x - 11, kh - 1, 16, 1, 0x5a4632)
            g.rect(x - 10, kh - 8, 1, 7, 0x3a3a3a); g.crate(x - 12, kh - 12, 5)
            g.rect(x - 6, 0, 6, 1, 0x5a4632)
        }
        g.planks(x, 0, w, h, plank)
        let roof: RGB = lv >= 7 ? 0xc9962e : 0x6b4226
        g.hip(x - 1, h, w + 2, 5, roof, rise: 2)
        g.hip(x + 1, h + 5, w - 2, 3, roof, rise: 0.6)
        g.rect(x + 5, h + 7, w - 10, 1, Pal.gold)
        if lv >= 5 {
            for wx in stride(from: x + 3, to: x + w - 3, by: 5) { g.window(wx, h - 4, 2, 2) }
            g.rect(x, h - 7, w, 1, 0x8e5f3a)
        }
        g.rect(cx - 4, 0, 8, 6, 0x4a2e1a); g.rect(cx - 1, 0, 1, 6, 0x6b4226); g.rect(cx - 4, 6, 8, 1, Pal.gold)
        if lv >= 4 { awning(g, cx - 6, 7, 12) }
        if lv >= 7 {
            g.wall(cx - 4, h + 8, 8, 4, 0xe6d3a8); g.dome(cx - 4, h + 12, 8, 5, 0xe3b73b); g.rect(cx - 1, h + 17, 2, 2, Pal.gold)
            g.window(cx - 1, h + 9, 2, 2)
        }
        if lv == 8 { g.window(x + 3, 9, 2, 3); g.window(x + w - 5, 9, 2, 3) }
        // Goods, on the right.
        let gx = x + w + 1
        g.crate(gx, 0, 4)
        if lv >= 4 { g.crate(gx, 4, 4) }
        if lv >= 5 { g.crate(gx + 4, 0, 4) }
        if lv == 8 { g.crate(gx + 4, 4, 4); g.rect(gx + 1, 8, 3, 2, Pal.gold) }
    }

    // MARK: Mystic: stones -> hut -> towers -> star tower

    private static func mystic(_ g: PixelCanvas, _ lv: Int) {
        let x = ox, purple: RGB = 0x7a5aae, roof: RGB = 0x9a6be0, dark: RGB = 0x4a3578
        if lv == 1 {
            g.rect(x, 0, 12, 2, 0x6f6f7a); g.rect(x + 1, 2, 4, 2, 0x8a8a96); g.rect(x + 8, 2, 3, 3, 0x7d7d89)
            g.rect(x + 5, 2, 3, 6, roof); g.rect(x + 6, 8, 1, 2, 0xc9a6ff); g.rect(x + 5, 3, 1, 4, 0xc9a6ff); g.set(x + 6, 5, Pal.magic)
            return
        }
        if lv == 2 {
            g.wall(x, 0, 11, 6, 0x8a6a4a)
            for (row, half) in [7, 6, 5, 4, 4, 3, 3, 2, 2, 1].enumerated() {
                g.rect(x + 5 - half + row / 4, 6 + row, half * 2 + 1, 1, row == 0 ? dark : roof)
            }
            g.rect(x + 8, 15, 2, 1, roof)
            g.rect(x + 2, 3, 2, 2, Pal.magic); g.door(x + 7, w: 3, h: 5, 0x2a1a3a)
            return
        }
        let w = [0, 0, 11, 11, 12, 13, 15, 15][lv - 1], h = [0, 0, 9, 14, 19, 23, 27, 31][lv - 1]
        let cx = x + w / 2
        // Side turrets, behind.
        func turret(_ tx: Int, _ th: Int) {
            g.bricks(tx, 0, 7, th, purple); g.cone(tx - 1, th, 9, 9, roof); g.rect(tx + 3, th - 5, 2, 3, Pal.magic)
        }
        if lv >= 5 { turret(x + w - 1, h / 2) }
        if lv >= 6 { turret(x - 6, h / 2 - 3) }
        g.bricks(x, 0, w, h, purple)
        g.rect(x - 1, h - 1, w + 2, 2, dark)
        if lv == 7 {
            g.dome(x - 1, h + 1, w + 2, 9, 0xaab0c6)
            g.rect(cx - 1, h + 2, 2, 8, 0x3a3f55)
            for i in 0..<6 { g.rect(cx + i, h + 6 + i, 3, 2, 0x555a70) }
        } else {
            g.cone(x - 1, h + 1, w + 2, [0, 0, 9, 10, 13, 14, 0, 14][lv - 1], roof)
            if lv == 8 {
                let top = h + 15
                g.rect(cx - 3, top + 1, 7, 1, Pal.lamp); g.rect(cx, top - 2, 1, 7, Pal.lamp); g.rect(cx - 1, top, 3, 3, Pal.lamp)
                for (dx, dy) in [(-10, 2), (10, 5), (-7, 8), (8, -3)] { g.rect(cx + dx, top + dy - 8, 2, 2, 0xc9a6ff) }
            }
        }
        for yy in stride(from: 9, to: h - 4, by: 6) { g.rect(cx - 1, yy, 2, 3, Pal.magic) }
        if lv >= 6 { g.rect(x - 1, h * 2 / 3, w + 2, 1, dark) }
        g.door(cx, w: 4, h: 6, 0x2a1a3a)
        if lv == 3 || lv == 4 {   // herb garden
            g.rect(x + w + 1, 0, 8, 1, 0x5a3d22)
            for (i, c) in [RGB(0x4f8f55), 0x9a6be0, 0x4f8f55, 0xe0679a].enumerated() { g.rect(x + w + 1 + i * 2, 1, 1, 2 + i % 2, c) }
        }
    }
}
