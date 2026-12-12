import CoreGraphics
import VillageCore

/// A thin, horizontal side-view verge. The sky supplies the depth; every building,
/// tree and resident stands on the same baseline, including at the first level.
enum WoodlandScenery {
    static func draw(_ g: PixelCanvas, _ c: Backdrop.Content, includeTrees: Bool = true) {
        let base = c.groundY
        for y in 0..<base {
            let depth = base - y
            g.rect(0, y, c.width, 1, depth <= 2 ? 0x82935b : depth <= 4 ? 0x60744b : 0x424d40)
        }
        var rng = SeededRNG(seed: 871)
        for x in stride(from: 3, to: c.width, by: 7) {
            let clear = !c.items.contains { x >= $0.x - 2 && x <= $0.x + $0.width + 2 }
            guard clear else { continue }
            let height = Int.random(in: 1...3, using: &rng)
            g.rect(x, base, 1, height, 0x809557)
            g.set(x - 1, base, 0x70874f)
            if x % 3 == 0 { g.set(x, base + height, [0xd4b8bd, 0xe8d59b, 0xc7cc9c][x % 3]) }
            if x % 11 == 0 {
                g.dome(x - 2, base, 8, 4, 0x69804e)
                g.rect(x, base + 3, 3, 1, 0x93a564)
            }
        }
        if let framing = c.framing {
            WoodlandGroves.draw(g,framing:framing,ground:base,includeTrees:includeTrees)
            WoodlandGroves.drawTransition(g,framing:framing,items:c.items,ground:base)
        }
    }
}
