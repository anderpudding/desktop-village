#if !DV_RELEASE
import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Writes the village's pictures and street plans for the website in `site/`, so the site never has to
/// repeat the layout rules. See site/scripts/export-art.sh.
@MainActor
enum SiteExport {
    static let size = (width: 640, height: 360, groundY: 11)

    /// `y` counts from the top of the atlas.
    struct Frame: Codable, Equatable { var x, y, w, h: Int }
    /// `key` names the same building at every level; `frame` is its picture at this one.
    struct Item: Codable, Equatable { var key, frame: String; var x: Int; var rear: Bool }
    struct Grove: Codable, Equatable { var frame: String; var x: Int; var far: Bool }
    /// Just above a chimney's mouth, from the lower left corner of its picture.
    struct Outlet: Codable, Equatable { var x, y: Int }
    struct Town: Codable {
        var width, height, groundY: Int
        var villages: [String: [[Item]]]
        var groves: [Grove]
        /// By the name of the picture they belong to.
        var chimneys: [String: [Outlet]]
    }

    private static let art = AtlasArt()
    private static let framing = VillageFraming.compute(width: size.width, metrics: art)
    private static let poses: [(String, ResidentPose)] = [
        ("idle", .idle), ("walkA", .walkA), ("passing", .passing), ("walkB", .walkB),
        ("carryA", .carryA), ("carryPassing", .carryPassing), ("carryB", .carryB),
    ]

    // MARK: Street plans

    static func town() -> Town {
        var villages: [String: [[Item]]] = [:]
        for c in Category.allCases { villages[c.rawValue] = (1...8).map { items(level: $0, leader: c) } }
        return Town(width: size.width, height: size.height, groundY: size.groundY, villages: villages,
                    groves: groveTrees().map(\.grove), chimneys: chimneys())
    }

    private static func chimneys() -> [String: [Outlet]] {
        var all: [String: [Outlet]] = [:]
        let plain = LandmarkAppearance(stage: 1, base: nil, accents: [])
        func add(_ name: String, _ kind: PlacedKind) {
            let outlets = art.chimneyOutlets(for: kind, landmark: plain).map { Outlet(x: $0.x, y: $0.y) }
            if !outlets.isEmpty { all[name] = outlets }
        }
        for c in Category.allCases { for level in 1...8 { add("building:\(c.rawValue):\(level)", .building(c, level: level)) } }
        for v in 0..<VillageLayout.houseVariantCount {
            add("house:\(v):low", .house(variant: v, tall: false))
            add("house:\(v):tall", .house(variant: v, tall: true))
        }
        return all
    }

    /// The same steps as VillageScene.refresh().
    private static func items(level: Int, leader: Category) -> [Item] {
        let v = Village.demo(level: level, leader: leader)
        let landmark = Landmark.appearance(stage: v.level, history: v.landmarkHistory)
        var levels: [Category: Int] = [:]
        for c in Category.allCases { levels[c] = v.buildingLevel(c) }
        let placed = framing.layout(level: v.level, buildingLevels: levels, leader: v.leader, landmark: landmark,
                                    relics: [], metrics: art)
        let hall = placed.firstIndex { $0.kind == .landmark }!
        // Houses are laid out from the hall outward, so counting from it finds the same house at every level.
        var keys: [Int: String] = [:]
        for (side, indices) in [("left", Array((0..<hall).reversed())), ("right", Array((hall + 1)..<placed.count))] {
            let houses = indices.filter { if case .house = placed[$0].kind { true } else { false } }
            for (n, i) in houses.enumerated() { keys[i] = "house:\(side):\(n)" }
        }
        let composition = VillageComposition.compute(items: placed, width: size.width, level: v.level)
        return composition.placements.compactMap { p in
            func item(_ key: String, _ frame: String) -> Item { Item(key: key, frame: frame, x: p.item.x, rear: p.isRear) }
            switch p.item.kind {
            case .landmark: return item("hall", "hall:\(landmark.stage)")
            case .building(let c, let level): return item("building:\(c.rawValue)", "building:\(c.rawValue):\(level)")
            case .house(let variant, let tall): return item(keys[p.sourceIndex]!, "house:\(variant):\(tall ? "tall" : "low")")
            case .tree, .relic: return nil
            }
        }
    }

    // MARK: Pictures

    private static func groveTrees() -> [(grove: Grove, image: CGImage)] {
        WoodlandGroves.plan(framing: framing).enumerated().map { n, tree in
            let g = PixelCanvas(width: 80, height: 60)
            var local = tree
            // Its branches are kept inside the grove, whose ends are scene columns too.
            local.x = 40; local.start += 40 - tree.x; local.end += 40 - tree.x
            WoodlandGroves.drawTree(g, tree: local, ground: 0)
            let left = (0..<g.width).first { x in (0..<g.height).contains { g.color(x, $0) != nil } } ?? 0
            return (Grove(frame: "grove:\(n)", x: tree.x - 40 + left, far: tree.far), g.cropped())
        }
    }

    private static func pictures() -> [String: CGImage] {
        var all: [String: CGImage] = [:]
        func building(_ name: String, _ image: CGImage) {
            all[name] = image
            let source = PixelCanvas(width: image.width, height: image.height)
            source.draw(image, x: 0, y: 0)
            let glass = PixelCanvas(width: image.width, height: image.height)
            for p in NightWindowLights.groups(in: source).joined() { glass.set(p.x, p.y, source.color(p.x, p.y)!) }
            all[name + "#windows"] = glass.image()
        }
        for level in 1...8 {
            let hall = LandmarkAppearance(stage: level, base: nil, accents: [])
            building("hall:\(level)", art.image(for: .landmark, landmark: hall))
            for c in Category.allCases {
                building("building:\(c.rawValue):\(level)", art.image(for: .building(c, level: level), landmark: hall))
            }
        }
        let plain = LandmarkAppearance(stage: 1, base: nil, accents: [])
        for v in 0..<VillageLayout.houseVariantCount {
            building("house:\(v):low", art.image(for: .house(variant: v, tall: false), landmark: plain))
            building("house:\(v):tall", art.image(for: .house(variant: v, tall: true), landmark: plain))
        }
        for style in 0..<art.residentStyleCount {
            for (name, pose) in poses { all["resident:\(style):\(name)"] = art.residentImage(style: style, pose: pose) }
        }
        for c in Category.allCases { all["file:\(c.rawValue)"] = art.fileImage(c, bundle: false) }
        // Never a real relic: finding out what they look like is part of the game.
        all["relic:unknown"] = art.image(for: .relic(id: "unknown"), landmark: plain)
        for tree in groveTrees() { all[tree.grove.frame] = tree.image }
        let ground = PixelCanvas(width: size.width, height: size.groundY + 14)
        WoodlandScenery.draw(ground, Backdrop.Content(
            width: size.width, height: size.height, groundY: size.groundY, sky: .day, items: [],
            landmark: plain, framing: framing), includeTrees: false)
        all["ground"] = ground.cropped()
        return all
    }

    /// Shelves of pictures, the tallest first, one pixel apart.
    static func atlas() -> (image: CGImage, frames: [String: Frame]) {
        let sprites = pictures().sorted { a, b in
            a.value.height == b.value.height ? a.key < b.key : a.value.height > b.value.height
        }
        let width = 1024
        var frames: [String: Frame] = [:]
        var x = 0, y = 0, shelf = 0
        for (name, image) in sprites {
            if x + image.width > width { x = 0; y += shelf + 1; shelf = 0 }
            frames[name] = Frame(x: x, y: y, w: image.width, h: image.height)
            x += image.width + 1
            shelf = max(shelf, image.height)
        }
        let g = PixelCanvas(width: width, height: y + shelf)
        for (name, image) in sprites { g.draw(image, x: frames[name]!.x, y: g.height - frames[name]!.y - image.height) }
        return (g.image(), frames)
    }

    // MARK: Files

    static func write(to folder: URL) throws {
        let sky = folder.appendingPathComponent("sky", isDirectory: true)
        try FileManager.default.createDirectory(at: sky, withIntermediateDirectories: true)
        let (image, frames) = atlas()
        try png(image, folder.appendingPathComponent("atlas.png"))
        let json = JSONEncoder()
        json.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try json.encode(frames).write(to: folder.appendingPathComponent("atlas.json"))
        try json.encode(town()).write(to: folder.appendingPathComponent("town.json"))
        let skySize = CGSize(width: size.width, height: size.height - size.groundY)
        for phase in SkyPhase.allCases {
            let layers = art.skyLayers(phase, size: skySize)
            func save(_ image: CGImage, _ name: String) throws {
                try png(image, sky.appendingPathComponent("\(phase.rawValue)-\(name).png"))
            }
            try save(layers.base, "base")
            for (n, cloud) in layers.clouds.enumerated() { try save(cloud, "cloud\(n)") }
            if let horizon = layers.horizon { try save(horizon, "horizon") }
        }
        print("wrote the website's art to \(folder.path)")
    }

    private static func png(_ image: CGImage, _ url: URL) throws {
        guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(out, image, nil)
        guard CGImageDestinationFinalize(out) else { throw CocoaError(.fileWriteUnknown) }
    }
}
#endif
