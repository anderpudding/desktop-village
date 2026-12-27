import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import VillageCore
import VillageResources

/// Loads the available 1x PNGs; unfinished art keeps its existing appearance.
/// Widths come from the very same image used for drawing, including the fallback.
final class AtlasArt: ArtProvider {
    private struct LandmarkKey: Hashable {
        var stage: Int
        var base: Category?
        var accents: [Category]
    }

    private let directory: URL
    private let legacyDirectory: URL
    private let fallback: ArtProvider
    private let hasSkylineOutlets: Bool
    private let isCottage: Bool
    private struct CottageAnchor: Decodable {
        struct Door: Decodable { var x: Int;var height: Int;var rounded: Bool }
        struct Mouth: Decodable { var x: Int;var y: Int }
        var door: Door
        var chimneys: [Mouth]
    }
    private let cottageAnchors: [String:CottageAnchor]
    private var images: [String: CGImage] = [:]
    private var missing: Set<String> = []
    private var landmarks: [LandmarkKey: CGImage] = [:]
    private let residents = ResidentArt()

    var residentStyleCount: Int { ResidentArt.styleCount }
    var carriedFileHeight: Int { ResidentArt.height }
    func residentImage(style: Int, pose: ResidentPose) -> CGImage { residents.image(style:style,pose:pose) }

    init(rootURL: URL = ArtResources.rootURL, region: String = "meadow", edition: String? = "cottage", fallback: ArtProvider = PlaceholderArt()) {
        let base = rootURL.appendingPathComponent(region, isDirectory: true)
        legacyDirectory = base
        directory = edition.map { base.appendingPathComponent($0, isDirectory: true) } ?? base
        self.fallback = fallback
        hasSkylineOutlets = edition == "skyline"
        isCottage = edition == "cottage"
        let manifest=directory.appendingPathComponent("anchors.json")
        cottageAnchors = edition == "cottage"
            ? ((try? Data(contentsOf:manifest)).flatMap { try? JSONDecoder().decode([String:CottageAnchor].self,from:$0) } ?? [:]) : [:]
    }

    func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int {
        image(for: kind, landmark: landmark).width
    }

    func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage {
        let loaded: CGImage?
        switch kind {
        case .landmark:
            loaded = landmarkImage(landmark)
        case .building(let category, let level):
            if let building = load("buildings/building_\(category.rawValue)_\(level)", maximum: (48, 64)) {
                // During incremental art delivery a PNG may outgrow an unfinished hall.
                // Keep its exact 1x pixels; use the stand-in until this hall can dominate it.
                let hall = image(for: .landmark, landmark: landmark)
                loaded = hall.width > building.width && hall.height > building.height
                    && hall.width * hall.height * 10 >= building.width * building.height * 15 ? building : nil
            } else {
                loaded = nil
            }
        case .house(let variant, let tall):
            loaded = load("houses/house_\(variant)_\(tall ? "tall" : "low")", maximum: (32, 40))
        case .relic(let id):
            if let relic = RelicCatalog.relic(id: id) {
                let grade: String
                switch relic.grade {
                case .common: grade = "common"
                case .rare: grade = "rare"
                case .epic: grade = "epic"
                case .legendary: grade = "legendary"
                }
                loaded = load("relics/relic_\(id)", maximum: (13, 24))
                    ?? load("relics/relic_\(grade)", maximum: (13, 24))
            } else {
                loaded = nil
            }
        case .tree:
            loaded = nil
        }
        return loaded ?? fallback.image(for: kind, landmark: landmark)
    }

    func villagerFrames(shirt: Int) -> [CGImage] {
        let n = ((shirt % ArtSpec.shirtCount) + ArtSpec.shirtCount) % ArtSpec.shirtCount
        // A walk cycle is atomic: never mix a new pose with an old character.
        guard let first = load("actors/villager_\(n)_0", maximum: (5, 9)),
              let second = load("actors/villager_\(n)_1", maximum: (5, 9)),
              first.width == second.width, first.height == second.height else {
            return fallback.villagerFrames(shirt: shirt)
        }
        return [first, second]
    }

    func fileImage(_ c: Category, bundle: Bool) -> CGImage {
        fallback.fileImage(c, bundle: bundle)
    }

    func entrance(for kind: PlacedKind, landmark: LandmarkAppearance) -> BuildingEntrance? {
        if isCottage {
            guard let (name,maximum)=cottageName(kind),let anchor=cottageAnchors[name],
                  FileManager.default.fileExists(atPath:directory.appendingPathComponent(name+".png").path),
                  let source=load(name,maximum:maximum),source === image(for:kind,landmark:landmark) else { return nil }
            let door=anchor.door,g=PixelCanvas(width:source.width,height:source.height)
            g.draw(source,x:0,y:0)
            guard door.x>=2,door.x+2<source.width,door.height==7,
                  (0..<door.height).allSatisfy({ y in ((door.x-2)...(door.x+2)).allSatisfy { g.color($0,y) != nil } }),
                  g.color(door.x+1,3)==0xd8b77b else { return nil }
            return BuildingEntrance(x:door.x,height:door.height,rounded:door.rounded)
        }
        guard hasSkylineOutlets else { return nil }
        let name: String, maximum: (Int,Int), center: Int, height: Int
        switch kind {
        case .house(let variant,let tall) where (0..<8).contains(variant):
            name = "houses/house_\(variant)_\(tall ? "tall" : "low")"
            maximum = (32,40);center = [24,26,28,30,24,32,28,26][variant]/2;height = 7
        case .building(let category,let level) where (2...8).contains(level) && category != .music:
            name = "buildings/building_\(category.rawValue)_\(level)";maximum = (48,64)
            let widths = category == .tech ? [18,24,28,30,32,34,36,38]
                : category == .trade ? [20,24,28,30,32,34,36,38] : [16,22,26,30,32,34,36,38]
            center = widths[level-1]/2 + (category == .tech ? 2 : 0)
            height = category == .art ? 7 : 6
        default: return nil
        }
        guard let source = load(name,maximum:maximum), source === image(for:kind,landmark:landmark),
              center>=2,center+2<source.width,source.height>=7 else { return nil }
        let pixels = PixelCanvas(width:source.width,height:source.height);pixels.draw(source,x:0,y:0)
        guard (0..<height).allSatisfy({ y in ((center-2)...(center+2)).allSatisfy { pixels.color($0,y) != nil } }),
              pixels.color(center+1,height-4) == 0xd8b77b else { return nil }
        return BuildingEntrance(x:center,height:height)
    }

    func sky(_ p: SkyPhase, size: CGSize) -> CGImage {
        fallback.sky(p, size: size)
    }

    func skyLayers(_ p: SkyPhase, size: CGSize) -> SkyLayers {
        fallback.skyLayers(p,size:size)
    }

    func chimneyOutlets(for kind: PlacedKind, landmark: LandmarkAppearance) -> [ChimneyOutlet] {
        if isCottage {
            guard let (name,maximum)=cottageName(kind),let anchor=cottageAnchors[name],
                  FileManager.default.fileExists(atPath:directory.appendingPathComponent(name+".png").path),
                  let source=load(name,maximum:maximum),source === image(for:kind,landmark:landmark) else { return [] }
            let g=PixelCanvas(width:source.width,height:source.height+1);g.draw(source,x:0,y:0)
            return anchor.chimneys.compactMap { mouth in
                guard (-1...1).allSatisfy({ dx in
                    g.color(mouth.x+dx,mouth.y-1)==0xaaa89b && g.color(mouth.x+dx,mouth.y)==nil
                }) else { return nil }
                return ChimneyOutlet(x:mouth.x,y:mouth.y)
            }
        }
        // These anchors belong to the skyline PNGs, never to a stand-in or an older edition.
        guard hasSkylineOutlets else { return [] }
        let name: String, maximum: (Int,Int), x: Int
        switch kind {
        case .house(let variant,let tall) where (2...7).contains(variant):
            name = "houses/house_\(variant)_\(tall ? "tall" : "low")"
            maximum = (32,40)
            x = [22,23,5,26,21,20][variant-2]
        case .building(.tech,let level) where (2...8).contains(level):
            name = "buildings/building_tech_\(level)"
            maximum = (48,64)
            // Authored canvas width; trimming an unused right column does not move the mouth.
            x = [24,28,30,32,34,36,38][level-2]-7
        default: return []
        }
        let authoredURL = directory.appendingPathComponent(name).appendingPathExtension("png")
        guard FileManager.default.fileExists(atPath:authoredURL.path),
              let source = load(name,maximum:maximum), source === image(for:kind,landmark:landmark) else { return [] }
        let pixels = PixelCanvas(width:source.width,height:source.height)
        pixels.draw(source,x:0,y:0)
        guard let mouth = pixels.color(x,source.height-1), [RGB(0xaaa89b),0x7b7d7d,0x50555d].contains(mouth) else { return [] }
        return [ChimneyOutlet(x:x,y:source.height)]
    }

    private func cottageName(_ kind: PlacedKind) -> (String,(Int,Int))? {
        switch kind {
        case .house(let variant,let tall): return ("houses/house_\(variant)_\(tall ? "tall" : "low")",(32,40))
        case .building(let category,let level): return ("buildings/building_\(category.rawValue)_\(level)",(48,64))
        default: return nil
        }
    }

    private func landmarkImage(_ appearance: LandmarkAppearance) -> CGImage? {
        let base = appearance.stage == 1 ? nil : appearance.base
        let key = LandmarkKey(stage: appearance.stage, base: base, accents: appearance.accents)
        if let cached = landmarks[key] { return cached }
        // An unfinished category-specific hall uses the woodland civic shell for
        // this exact stage, so complete research PNGs never need to disappear.
        let named = load("landmarks/landmark_base_\(base?.rawValue ?? "neutral")_\(appearance.stage)", maximum: (110, 112))
        guard let image = named ?? load("landmarks/landmark_base_neutral_\(appearance.stage)", maximum: (110, 112)) else { return nil }
        let layers = appearance.stage == 1 ? [] : appearance.accents.compactMap { category -> CGImage? in
            guard let layer = load("landmarks/landmark_accent_\(category.rawValue)_\(appearance.stage)",
                                   maximum: (110, 112)),
                  layer.width == image.width, layer.height == image.height else { return nil }
            return layer
        }
        // Missing accents wait for their art; the saved building history stays intact.
        // Do not transplant placeholder decorations onto an unrelated PNG silhouette.
        guard !layers.isEmpty else {
            landmarks[key] = image
            return image
        }
        let canvas = PixelCanvas(width: image.width, height: image.height)
        canvas.draw(image, x: 0, y: 0)
        for layer in layers { canvas.draw(layer, x: 0, y: 0) }
        let composed = canvas.image()
        landmarks[key] = composed
        return composed
    }

    private func load(_ name: String, maximum: (Int, Int)) -> CGImage? {
        if let cached = images[name] { return cached }
        guard !missing.contains(name) else { return nil }
        let preferred = directory.appendingPathComponent(name).appendingPathExtension("png")
        let url = FileManager.default.fileExists(atPath: preferred.path) ? preferred
            : legacyDirectory.appendingPathComponent(name).appendingPathExtension("png")
        guard FileManager.default.fileExists(atPath: url.path),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              (CGImageSourceGetType(source) as String?) == UTType.png.identifier,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width > 0, image.height > 0,
              image.width <= maximum.0, image.height <= maximum.1 else {
            missing.insert(name)
            return nil
        }
        images[name] = image
        return image
    }
}
