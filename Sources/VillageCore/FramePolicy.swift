import Foundation
import CoreGraphics

/// When and how fast a scene is drawn, and at what scale.
public enum FramePolicy {
    public static let fullFPS = 30
    public static let reducedFPS = 15
    public static let maxDT: Double = 0.1

    public static func framesPerSecond(lowPowerMode: Bool, onBattery: Bool) -> Int {
        lowPowerMode || onBattery ? reducedFPS : fullFPS
    }

    /// Scenery-only screens may also have drifting clouds. Hidden screens still stop.
    public static func shouldRun(visible: Bool, displayAsleep: Bool, hasVillage: Bool, hasAmbientMotion: Bool = false) -> Bool {
        visible && !displayAsleep && (hasVillage || hasAmbientMotion)
    }

    /// Seconds to advance the scene by; a pause, sleep or stall never becomes one huge step.
    public static func clampedDT(_ elapsed: Double) -> Double {
        guard elapsed > 0 else { return 0 }   // also false for NaN
        return min(elapsed, maxDT)
    }

    /// Screen points per logical pixel: fewer on a narrow screen, so that there is room for houses, or at the very
    /// least (below 427 pixels there is not) for the landmark and the research buildings.
    public static func pixelScale(for screenSize: CGSize) -> CGFloat {
        var scale: CGFloat = screenSize.height <= 1200 ? 3 : 4
        while scale > 2, screenSize.width / scale < 576 { scale -= 1 }
        return screenSize.width / scale < 427 ? 1 : scale
    }

    /// Scene size in logical pixels, rounded up so the scaled scene covers the whole screen.
    public static func logicalSize(for screenSize: CGSize) -> CGSize {
        let scale = pixelScale(for: screenSize)
        return CGSize(width: (screenSize.width / scale).rounded(.up),
                      height: (screenSize.height / scale).rounded(.up))
    }
}

/// Which screen windows to open, close or leave alone. Keys are display keys, sorted.
public struct WindowPlan: Equatable, Sendable {
    public var add: [String]
    public var remove: [String]
    public var keep: [String]

    /// `wanted` is the result of `ScreenAssignment.resolve`; `.off` means no window.
    public init(open: Set<String>, wanted: [String: ScreenContent]) {
        let target = Set(wanted.filter { $0.value != .off }.keys)
        add = target.subtracting(open).sorted()
        remove = open.subtracting(target).sorted()
        keep = open.intersection(target).sorted()
    }
}

#if !DV_RELEASE
extension ScreenAssignment {
    /// Development aid (`DV_ALL_SCREENS=1`): secondary screens without a saved entry show the sky.
    public static func showingAllScreens(
        saved: [String: ScreenContent], screenIDs: [String], mainScreenID: String
    ) -> [String: ScreenContent] {
        var result = saved
        for id in screenIDs where id != mainScreenID && result[id] == nil {
            result[id] = .skyOnly
        }
        return result
    }
}
#endif

/// What the system tells us about one connected display.
public struct DisplayIdentity: Equatable, Sendable {
    public var displayID: UInt32
    public var uuid: String?
    public var vendor: UInt32
    public var model: UInt32
    public var serial: UInt32

    public init(displayID: UInt32, uuid: String?, vendor: UInt32, model: UInt32, serial: UInt32) {
        self.displayID = displayID
        self.uuid = uuid
        self.vendor = vendor
        self.model = model
        self.serial = serial
    }
}

public enum DisplayKey {
    /// One distinct, storable key per connected display, by display ID: the display's UUID, or its
    /// hardware numbers when it has none. Displays that still look identical are numbered in
    /// display-ID order, so the result does not depend on the order of `displays`.
    public static func keys(for displays: [DisplayIdentity]) -> [UInt32: String] {
        var result: [UInt32: String] = [:]
        var uses: [String: Int] = [:]
        for d in displays.sorted(by: { $0.displayID < $1.displayID }) where result[d.displayID] == nil {
            let base = d.uuid ?? "display-\(d.vendor)-\(d.model)-\(d.serial)"
            uses[base, default: 0] += 1
            let n = uses[base]!
            result[d.displayID] = n == 1 ? base : "\(base)#\(n)"
        }
        return result
    }
}
