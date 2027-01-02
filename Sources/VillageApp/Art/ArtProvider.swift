import CoreGraphics
import VillageCore

/// Objective-C has a `Category` too; in this app the name means ours.
typealias Category = VillageCore.Category

/// Local logical pixels, immediately above an authored chimney mouth.
struct ChimneyOutlet: Equatable {
    var x: Int, y: Int
}

struct BuildingEntrance: Equatable { var x: Int; var height: Int; var rounded = false }

/// Where every picture in the scene comes from. Images are in logical pixels (1 image pixel = 1 logical
/// pixel), upright, with the sprite standing on the bottom row. See docs/art-format.md.
protocol ArtProvider: ArtMetrics {
    /// As wide as `width(of:landmark:)` says.
    func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage
    /// Two walking frames, facing right. The first is also the standing pose.
    func villagerFrames(shirt: Int) -> [CGImage]
    var residentStyleCount: Int { get }
    var carriedFileHeight: Int { get }
    func residentImage(style: Int, pose: ResidentPose) -> CGImage
    /// A falling or carried file, or the bundle (cart) that stands for many.
    func fileImage(_ c: Category, bundle: Bool) -> CGImage
    /// An empty cart facing right; its top row is the bed.
    var relicCart: CGImage { get }
    /// Sky and distant mountains; the bottom row meets the ground line.
    func sky(_ p: SkyPhase, size: CGSize) -> CGImage
    func skyLayers(_ p: SkyPhase, size: CGSize) -> SkyLayers
    func chimneyOutlets(for kind: PlacedKind, landmark: LandmarkAppearance) -> [ChimneyOutlet]
    func entrance(for kind: PlacedKind, landmark: LandmarkAppearance) -> BuildingEntrance?
}

extension ArtProvider {
    func entrance(for kind: PlacedKind, landmark: LandmarkAppearance) -> BuildingEntrance? { nil }
    var relicCart: CGImage { PlaceholderArt.relicCart }
    var residentStyleCount: Int { ArtSpec.shirtCount }
    var carriedFileHeight: Int { villagerFrames(shirt:0)[0].height }
    func residentImage(style: Int, pose: ResidentPose) -> CGImage {
        let frames = villagerFrames(shirt:style)
        return frames[pose.gait == 1 ? min(1,frames.count-1) : 0]
    }

    func chimneyOutlets(for kind: PlacedKind, landmark: LandmarkAppearance) -> [ChimneyOutlet] { [] }

    /// Providers with a single sky image keep working without inventing movable clouds.
    func skyLayers(_ p: SkyPhase, size: CGSize) -> SkyLayers {
        SkyLayers(base:sky(p,size:size),clouds:[],horizon:nil)
    }
}

enum ArtSpec {
    /// Wardrobe size for the legacy two-frame PNG API.
    static let shirtCount = 6
}
