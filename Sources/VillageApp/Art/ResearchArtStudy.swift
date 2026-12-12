#if !DV_RELEASE
import CoreGraphics
import VillageCore

/// Development-only: show one research art level without changing game progression.
final class ResearchArtStudy: ArtProvider {
    private let art: ArtProvider
    private(set) var level: Int

    init(art: ArtProvider, level: Int) {
        self.art = art
        self.level = min(8, max(1, level))
    }

    func advance() { level = level == 8 ? 1 : level + 1 }

    func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage {
        if case .building(let category, _) = kind {
            return art.image(for: .building(category, level: level), landmark: landmark)
        }
        return art.image(for: kind, landmark: landmark)
    }

    func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int {
        image(for: kind, landmark: landmark).width
    }

    func villagerFrames(shirt: Int) -> [CGImage] { art.villagerFrames(shirt: shirt) }
    var residentStyleCount: Int { art.residentStyleCount }
    var carriedFileHeight: Int { art.carriedFileHeight }
    func residentImage(style: Int, pose: ResidentPose) -> CGImage { art.residentImage(style:style,pose:pose) }
    func fileImage(_ c: Category, bundle: Bool) -> CGImage { art.fileImage(c, bundle: bundle) }
    func sky(_ p: SkyPhase, size: CGSize) -> CGImage { art.sky(p, size: size) }
    func skyLayers(_ p: SkyPhase, size: CGSize) -> SkyLayers { art.skyLayers(p,size:size) }
    func chimneyOutlets(for kind: PlacedKind, landmark: LandmarkAppearance) -> [ChimneyOutlet] {
        if case .building(let category,_) = kind {
            return art.chimneyOutlets(for:.building(category,level:level),landmark:landmark)
        }
        return art.chimneyOutlets(for:kind,landmark:landmark)
    }
    func entrance(for kind: PlacedKind, landmark: LandmarkAppearance) -> BuildingEntrance? {
        if case .building(let category,_) = kind { return art.entrance(for:.building(category,level:level),landmark:landmark) }
        return art.entrance(for:kind,landmark:landmark)
    }
}
#endif
