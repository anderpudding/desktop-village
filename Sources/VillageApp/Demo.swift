import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Development switches, read from the environment. Copies for other people are built with DV_RELEASE, which
/// leaves all of them out (see scripts/bundle.sh).
///
///     DV_DEMO=1               a random file falls every 3 seconds
///     DV_DEMO_LEVEL=<1-8>     show a made-up village of that level (nothing is saved)
///     DV_DEMO_LEADER=<name>   its main category (default art)
///     DV_DEMO_SKY=<phase>     dawn | day | sunset | night
///     DV_DEMO_SNAPSHOT=<path> write a PNG of the scene and quit; with a path ending in "/", a whole set
///     DV_DEMO_SIZE=<w>x<h>    screen size in points for the snapshot (default: the main screen)
///     DV_UI_SNAPSHOT=<prefix> debug builds: write PNGs of the windows, in both languages, and quit (see UISnapshots)
///     DV_TRASH_DIR=<folder>   watch this folder instead of the trash; several with ":" (see TrashAccess)
///     DV_DATA_DIR=<folder>    keep the save here instead of in Application Support (see AppDelegate)
///
/// With DV_DATA_DIR or any DV_DEMO_... the Mac's own wallpaper is never changed (see WallpaperDecision).
struct DemoOptions {
    var dropsFiles = false
    var village: Village?
    var sky: SkyPhase?

    #if !DV_RELEASE
    var snapshotPath: String?
    var snapshotSize: CGSize?

    init(environment env: [String: String]) {
        dropsFiles = env["DV_DEMO"] == "1"
        let leader = env["DV_DEMO_LEADER"].flatMap(Category.init(rawValue:)) ?? .art
        village = env["DV_DEMO_LEVEL"].flatMap { Int($0) }.map { Village.demo(level: $0, leader: leader) }
        sky = env["DV_DEMO_SKY"].flatMap(SkyPhase.init(rawValue:))
        snapshotPath = env["DV_DEMO_SNAPSHOT"].flatMap { $0.isEmpty ? nil : $0 }
        if let parts = env["DV_DEMO_SIZE"]?.split(separator: "x").compactMap({ Double($0) }), parts.count == 2, parts[0] > 0, parts[1] > 0 {
            snapshotSize = CGSize(width: parts[0], height: parts[1])
        }
    }
    #endif
}

#if !DV_RELEASE
@MainActor
enum DemoSnapshots {
    static func write(to path: String, _ demo: DemoOptions) {
        let size = demo.snapshotSize ?? NSScreen.screens.first?.frame.size ?? CGSize(width: 1728, height: 1117)
        guard path.hasSuffix("/") else {
            save(scene(size, demo.village ?? .demo(level: 5), demo.sky ?? .sunset).snapshot(), path)
            return
        }
        try? FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        let leaders = Category.allCases
        for level in 1...8 {
            save(scene(size, .demo(level: level, leader: leaders[(level + 2) % 6]), .sunset).snapshot(), path + "level\(level).png")
        }
        // Screens with little room: an old MacBook Air and Pro, and a monitor on its side.
        for (w, h) in [(1280, 800), (1440, 900), (1080, 1920)] {
            save(scene(CGSize(width: w, height: h), .demo(level: 8), .day).snapshot(), path + "level8-\(w)x\(h).png")
        }
        for sky in SkyPhase.allCases {
            save(scene(size, .demo(level: 6, leader: .art), sky).snapshot(), path + "sky-\(sky.rawValue).png")
        }
        save(scene(size, nil, .night).snapshot(), path + "sky-only.png")
        save(bigCleanup(size), path + "bundles.png")
        wallpaper(size, path)
        save(buildings(), path + "buildings.png")
        save(landmarks(), path + "landmarks.png")
        save(extras(), path + "sprites.png")
        checkLandmarkSizes()
    }

    /// A scene that has been running for a while, with files at every stage of their journey.
    private static func scene(_ size: CGSize, _ village: Village?, _ sky: SkyPhase) -> VillageView {
        let view = makeView(size, village, sky)
        for step in 0..<420 {
            if step == 60 { view.spawnDeletion([.art, .trade]) }
            if step == 150 { view.spawnDeletion([.music]) }
            if step == 290 { view.spawnDeletion([.tech, .mystic]) }
            if step == 370 { view.spawnDeletion([.history, .art, .music]) }
            view.tick(dt: 1.0 / 30)
        }
        return view
    }

    /// The picture for the Mac wallpaper, and the scene it was taken from: the same without files.
    private static func wallpaper(_ size: CGSize, _ path: String) {
        let view = scene(size, .demo(level: 5, leader: .art), .sunset)
        save(view.snapshot(), path + "wallpaper-scene.png")
        if let image = view.picture(scale: 2)?.render() { save(image, path + "wallpaper-sample.png") }
    }

    /// Dozens of files thrown out at once, caught while some bundles are falling and others are being pulled.
    private static func bigCleanup(_ size: CGSize) -> CGImage {
        let view = makeView(size, .demo(level: 6, leader: .art), .day)
        let all = Category.allCases
        for step in 0..<20_000 {
            if step % 400 == 30 { view.spawnDeletion((0..<23).map { _ in all.randomElement()! }) }
            view.tick(dt: 1.0 / 30)
            let bundles = view.filesInTown.filter(\.isBundle)
            let falling = bundles.contains { $0.height > 60 && $0.height < 250 }
            let pulled = bundles.filter(\.isCarried)
            if falling, Set(pulled.map(\.carrierFacing)).count == 2 {   // pulled both ways
                for b in pulled { print("pulled: \(b.category) at \(Int(b.x)), facing \(b.carrierFacing ?? 0)") }
                return view.snapshot()
            }
        }
        print("bundles.png: never saw bundles falling and pulled both ways at once")
        return view.snapshot()
    }

    private static func makeView(_ size: CGSize, _ village: Village?, _ sky: SkyPhase) -> VillageView {
        let view = VillageView(logicalSize: FramePolicy.logicalSize(for: size),
                               pixelScale: FramePolicy.pixelScale(for: size), art: PlaceholderArt())
        view.frame = NSRect(origin: .zero, size: size)
        view.show(SceneLook(sky: sky, village: village, groundInset: 4))
        return view
    }

    // MARK: Sheets

    private static func sheet(columns: Int, rows: Int, cell: (w: Int, h: Int), scale: Int,
                              _ sprite: (Int, Int) -> CGImage?) -> CGImage {
        let g = PixelCanvas(width: columns * cell.w, height: rows * cell.h)
        for row in 0..<rows {
            let y = (rows - 1 - row) * cell.h
            g.rect(0, y, g.width, cell.h, 0x8f7f9c)
            g.rect(0, y, g.width, 5, 0x4d7a42); g.rect(0, y + 4, g.width, 1, 0x6fa055)
            for column in 0..<columns {
                guard let s = sprite(column, row) else { continue }
                g.draw(s, x: column * cell.w + (cell.w - s.width) / 2, y: y + 5)
            }
        }
        let small = g.image()
        let big = CGContext(data: nil, width: small.width * scale, height: small.height * scale, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
        big.interpolationQuality = .none
        big.draw(small, in: CGRect(x: 0, y: 0, width: big.width, height: big.height))
        return big.makeImage()!
    }

    private static func buildings() -> CGImage {
        let art = PlaceholderArt(), plain = LandmarkAppearance(stage: 1, base: nil, accents: [])
        return sheet(columns: 8, rows: 6, cell: (56, 64), scale: 4) { column, row in
            art.image(for: .building(Category.allCases[row], level: column + 1), landmark: plain)
        }
    }

    private static func landmarks() -> CGImage {
        let art = PlaceholderArt(), all = Category.allCases
        return sheet(columns: 8, rows: 8, cell: (112, 108), scale: 2) { column, row in
            if row < 6 { return art.image(for: .landmark, landmark: LandmarkAppearance(stage: column + 1, base: all[row], accents: [])) }
            if row == 6 {   // one decoration at a time, then all of them
                let accents = column < 6 ? [all[column]] : all.filter { $0 != .history }
                let base: Category? = column == 0 ? .trade : column < 6 ? .art : column == 6 ? .history : nil
                return art.image(for: .landmark, landmark: LandmarkAppearance(stage: 6, base: base, accents: accents))
            }
            return art.image(for: .landmark, landmark: LandmarkAppearance(stage: column + 1, base: nil, accents: []))
        }
    }

    private static func extras() -> CGImage {
        let art = PlaceholderArt(), plain = LandmarkAppearance(stage: 1, base: nil, accents: [])
        var sprites: [CGImage] = []
        for v in 0..<3 { for tall in [false, true] { sprites.append(art.image(for: .house(variant: v, tall: tall), landmark: plain)) } }
        for v in 0..<3 { sprites.append(art.image(for: .tree(variant: v), landmark: plain)) }
        for n in 0..<ArtSpec.shirtCount { sprites += art.villagerFrames(shirt: n) }
        for c in Category.allCases { sprites += [art.fileImage(c, bundle: false), art.fileImage(c, bundle: true)] }
        for r in RelicCatalog.all { sprites.append(art.image(for: .relic(id: r.id), landmark: plain)) }
        sprites.append(art.image(for: .relic(id: "unknown"), landmark: plain))
        let columns = 12
        return sheet(columns: columns, rows: (sprites.count + columns - 1) / columns, cell: (20, 36), scale: 5) { column, row in
            let i = row * columns + column
            return i < sprites.count ? sprites[i] : nil
        }
    }

    /// The landmark must tower over every research building, even one that is a level ahead.
    private static func checkLandmarkSizes() {
        let art = PlaceholderArt()
        for stage in 1...8 {
            let bases: [Category?] = stage == 1 ? [nil] : Category.allCases
            for base in bases {
                let hall = art.image(for: .landmark, landmark: LandmarkAppearance(stage: stage, base: base, accents: []))
                for c in Category.allCases {
                    let b = art.image(for: .building(c, level: min(8, stage + 1)), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
                    let sizes = "\(hall.width)x\(hall.height) vs \(b.width)x\(b.height)"
                    if hall.width <= b.width || hall.height <= b.height || hall.width * hall.height * 10 < b.width * b.height * 15 {
                        print("landmark too small: stage \(stage) \(base?.rawValue ?? "plain") \(sizes) \(c.rawValue)")
                    }
                    if b.width > 48 || b.height > 64 { print("building too big: \(c.rawValue) \(b.width)x\(b.height)") }
                }
            }
        }
        print("size check done")
    }

    private static func save(_ image: CGImage, _ path: String) {
        let url = URL(fileURLWithPath: path)
        guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            print("cannot write \(path)"); return
        }
        CGImageDestinationAddImage(out, image, nil)
        print(CGImageDestinationFinalize(out) ? "wrote \(path)" : "cannot write \(path)")
    }
}
#endif
