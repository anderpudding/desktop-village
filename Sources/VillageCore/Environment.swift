import Foundation
import CoreGraphics

public enum SkyPhase: String, Codable, CaseIterable, Sendable {
    case dawn, day, sunset, night
}

public enum SkyMode: Codable, Hashable, Sendable {
    case auto
    case fixed(SkyPhase)
}

public enum DayPhase {
    /// Hour-based: 05–06 dawn, 07–16 day, 17–18 sunset, otherwise night.
    public static func phase(at date: Date, calendar: Calendar) -> SkyPhase {
        switch calendar.component(.hour, from: date) {
        case 5, 6: return .dawn
        case 7...16: return .day
        case 17, 18: return .sunset
        default: return .night
        }
    }

    public static func resolve(_ mode: SkyMode, at date: Date, calendar: Calendar) -> SkyPhase {
        switch mode {
        case .auto: return phase(at: date, calendar: calendar)
        case .fixed(let phase): return phase
        }
    }
}

public enum DockPlacement: String, Codable, CaseIterable, Sendable {
    case auto, aboveDock, screenBottom
}

public enum GroundInset {
    /// Points from the screen's bottom edge where the village ground sits.
    /// `bottomInset` is measured from the global frame, so it stays correct for
    /// screens whose origin is non-zero or negative (secondary monitors).
    public static func points(
        frame: CGRect,
        visibleFrame: CGRect,
        placement: DockPlacement,
        assumedDockHeight: CGFloat = 70
    ) -> CGFloat {
        let bottomInset = visibleFrame.minY - frame.minY
        let dockVisible = bottomInset > 10
        switch placement {
        case .auto: return dockVisible ? bottomInset : 4
        case .aboveDock: return dockVisible ? bottomInset : assumedDockHeight
        case .screenBottom: return 0
        }
    }
}

public enum ScreenContent: Codable, Hashable, Sendable {
    case village(UUID)
    case skyOnly
    case off
}

public enum ScreenAssignment {
    /// Saved entries win (a saved village that no longer exists falls back to `activeVillage`).
    /// Unsaved main screen -> `activeVillage`; other unsaved screens -> `.off`.
    /// Saved entries for disconnected screens are simply absent from the result;
    /// callers keep them on disk.
    public static func resolve(
        screenIDs: [String],
        mainScreenID: String,
        saved: [String: ScreenContent],
        activeVillage: UUID,
        existingVillages: Set<UUID>
    ) -> [String: ScreenContent] {
        var result: [String: ScreenContent] = [:]
        for id in screenIDs {
            if let content = saved[id] {
                if case .village(let village) = content, !existingVillages.contains(village) {
                    result[id] = .village(activeVillage)
                } else {
                    result[id] = content
                }
            } else {
                result[id] = id == mainScreenID ? .village(activeVillage) : .off
            }
        }
        return result
    }
}

public enum ScreenNames {
    /// Numbers the names that occur more than once, so that each can be told apart.
    public static func numbered(_ names: [String]) -> [String] {
        let counts = Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +)
        var used: [String: Int] = [:]
        return names.map { name in
            guard counts[name, default: 0] > 1 else { return name }
            used[name, default: 0] += 1
            return "\(name) (\(used[name, default: 0]))"
        }
    }
}
