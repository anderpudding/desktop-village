import Foundation
import CoreGraphics

/// Everything that decides what one screen draws.
public struct SceneLook: Equatable, Sendable {
    public var sky: SkyPhase
    /// nil means scenery only.
    public var village: Village?
    /// Points from the screen's bottom edge; see `GroundInset`.
    public var groundInset: CGFloat

    public init(sky: SkyPhase, village: Village?, groundInset: CGFloat) {
        self.sky = sky
        self.village = village
        self.groundInset = groundInset
    }

    public static func resolve(
        content: ScreenContent, villages: [Village],
        skyMode: SkyMode, dockPlacement: DockPlacement,
        frame: CGRect, visibleFrame: CGRect,
        date: Date, calendar: Calendar
    ) -> SceneLook {
        var village: Village?
        if case .village(let id) = content { village = villages.first { $0.id == id } }
        return SceneLook(
            sky: DayPhase.resolve(skyMode, at: date, calendar: calendar),
            village: village,
            groundInset: GroundInset.points(frame: frame, visibleFrame: visibleFrame, placement: dockPlacement))
    }
}

extension GroundInset {
    /// The inset in whole logical pixels, rounded up so the Dock never covers the ground line.
    public static func logicalPixels(points: CGFloat, pixelScale: CGFloat) -> Int {
        guard points.isFinite, points > 0, pixelScale > 0 else { return 0 }
        return Int((points / pixelScale).rounded(.up))
    }
}

extension RelicGrade {
    /// Seconds between glints of a relic on its way; nil for one that does not glint.
    public var glintInterval: Double? {
        switch self {
        case .common: return nil
        case .rare: return 6
        case .epic: return 3
        case .legendary: return 1.5
        }
    }

    /// Unknown ids (from a newer save) count as common.
    public static func ofRelic(id: String) -> RelicGrade {
        RelicCatalog.relic(id: id)?.grade ?? .common
    }
}
