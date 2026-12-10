import CoreGraphics
import VillageCore

/// Objective-C has a `Category` too; in this app the name means ours.
typealias Category = VillageCore.Category

/// Where every picture in the scene comes from. Images are in logical pixels (1 image pixel = 1 logical
/// pixel), upright, with the sprite standing on the bottom row. See docs/art-format.md.
protocol ArtProvider: ArtMetrics {
    /// As wide as `width(of:landmark:)` says.
    func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage
    /// Two walking frames, facing right. The first is also the standing pose.
    func villagerFrames(shirt: Int) -> [CGImage]
    /// A falling or carried file, or the bundle (cart) that stands for many.
    func fileImage(_ c: Category, bundle: Bool) -> CGImage
    /// Sky and distant mountains; the bottom row meets the ground line.
    func sky(_ p: SkyPhase, size: CGSize) -> CGImage
}

enum ArtSpec {
    /// Number of different villagers.
    static let shirtCount = 6
}
