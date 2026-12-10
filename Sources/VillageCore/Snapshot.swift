import Foundation

// MARK: When

/// Why the wallpaper needs a new picture of the village.
public enum SnapshotReason: Equatable, Sendable {
    case launch, villageLevelUp, buildingLevelUp, relicPlaced, skyPhaseChanged, settingsChanged

    /// Nil when none of the events changes the picture.
    public init?(_ events: [GameEvent]) {
        for event in events {
            switch event {
            case .villageLevelUp, .villageFounded: self = .villageLevelUp
            case .buildingLevelUp: self = .buildingLevelUp
            case .relicFound: self = .relicPlaced
            case .researched, .expeditionWaiting: continue
            }
            return
        }
        return nil
    }
}

/// Keeps the wallpaper from changing too often.
public struct SnapshotPolicy: Sendable {
    private let maxPerHour: Int
    private let minSpacing: TimeInterval
    private var refreshes: [Date] = []
    private var pending = false

    public init(maxPerHour: Int = 4, minSpacing: TimeInterval = 60) {
        self.maxPerHour = maxPerHour
        self.minSpacing = minSpacing
    }

    /// True means: refresh now. Launching and changed settings never wait; anything else that is too soon
    /// is remembered for `duePending`.
    public mutating func shouldRefresh(_ reason: SnapshotReason, now: Date) -> Bool {
        guard reason == .launch || reason == .settingsChanged || hasRoom(now) else {
            pending = true
            return false
        }
        refreshed(now)
        return true
    }

    /// True once when a refresh that had to wait may happen.
    public mutating func duePending(now: Date) -> Bool {
        guard pending, hasRoom(now) else { return false }
        refreshed(now)
        return true
    }

    private mutating func refreshed(_ now: Date) {
        refreshes = lastHour(now) + [now]
        pending = false
    }

    private func hasRoom(_ now: Date) -> Bool {
        let recent = lastHour(now)
        return recent.count < maxPerHour && recent.allSatisfy { now.timeIntervalSince($0) >= minSpacing }
    }

    /// Leaves out times in the future: the clock has been set back.
    private func lastHour(_ now: Date) -> [Date] {
        refreshes.filter { (0..<3600).contains(now.timeIntervalSince($0)) }
    }
}

// MARK: Whether

/// A development run never changes the wallpaper.
public struct DevelopmentRun: Equatable, Sendable {
    public var dataDirectoryOverridden: Bool
    public var demo: Bool

    /// That a variable is there is enough, whatever it says.
    public init(environment: [String: String]) {
        dataDirectoryOverridden = environment["DV_DATA_DIR"] != nil
        demo = environment.keys.contains { $0.hasPrefix("DV_DEMO") }
    }
}

/// Whether a screen's wallpaper may be changed. Every change is decided here.
public enum WallpaperDecision: Equatable, Sendable {
    public enum Purpose: Sendable {
        /// Show the village.
        case match
        /// Put the user's own wallpaper back.
        case restore
    }

    public enum Obstacle: String, Sendable {
        case notAnswered, syncOff, syncOn, screenOff
    }

    case change
    /// Development: only say what would have been done. With an obstacle, that is nothing.
    case dryRun(Obstacle?)
    case leaveAlone(Obstacle)

    public static func decide(_ purpose: Purpose, answered: Bool, sync: Bool, dataDirectoryOverridden: Bool,
                              demo: Bool, content: ScreenContent) -> WallpaperDecision {
        let obstacle: Obstacle? = switch purpose {
        case _ where !answered: .notAnswered
        case .match where !sync: .syncOff
        case .match where content == .off: .screenOff
        case .restore where sync: .syncOn
        default: nil
        }
        if dataDirectoryOverridden || demo { return .dryRun(obstacle) }
        return obstacle.map { .leaveAlone($0) } ?? .change
    }
}

// MARK: The user's own wallpaper

public enum WallpaperRestorability {
    /// Whether setting this picture again gives the same wallpaper. For wallpapers that move or come from
    /// macOS itself, the system only tells us a picture that stands in for them.
    public static func isRestorable(_ url: URL?) -> Bool {
        guard let url, url.isFileURL, url.pathExtension.lowercased() != "madesktop" else { return false }
        let path = url.standardizedFileURL.path
        return path != "/System/Library/CoreServices/DefaultDesktop.heic" && !path.hasPrefix("/System/Library/Wallpapers/")
    }

    /// The same, for a picture that has to be there still.
    public static func isRestorable(_ url: URL?, fileExists: (URL) -> Bool) -> Bool {
        guard let url, isRestorable(url) else { return false }
        return fileExists(url)
    }
}

public enum WallpaperOriginals {
    /// The wallpaper the user had before the village, if known. A picture of ours never is: it only looks like
    /// one after the settings were lost.
    public static func original(current: URL?, recorded: URL?, ourFolders: [URL]) -> URL? {
        [recorded, current].compactMap { $0 }.first { !isOurs($0, ourFolders) }
    }

    /// What to write down before the first change; nil when there is nothing (more) to write down.
    public static func toRecord(current: URL?, recorded: URL?, ourFolders: [URL]) -> URL? {
        let original = original(current: current, recorded: recorded, ourFolders: ourFolders)
        return original == recorded ? nil : original
    }

    public static func isOurs(_ url: URL, _ ourFolders: [URL]) -> Bool {
        let path = url.standardizedFileURL.path.lowercased()
        return ourFolders.contains { path.hasPrefix($0.standardizedFileURL.path.lowercased() + "/") }
    }
}

/// How to go back to the wallpapers the user had. All lists hold screen keys, sorted.
public struct RestorePlan: Equatable, Sendable {
    public var now: [String: URL] = [:]
    /// Screens that are not connected.
    public var later: [String] = []
    /// Only the user can bring these back.
    public var byHand: [String] = []

    /// `connected` holds what each connected screen shows at the moment.
    public init(originals: [String: URL], connected: [String: URL?], ourFolders: [URL], fileExists: (URL) -> Bool) {
        for (key, recorded) in originals {
            let restorable = !WallpaperOriginals.isOurs(recorded, ourFolders)
                && WallpaperRestorability.isRestorable(recorded, fileExists: fileExists)
            if !restorable {
                byHand.append(key)
            } else if connected.keys.contains(key) {
                now[key] = recorded
            } else {
                later.append(key)
            }
        }
        // Showing the village, but nobody knows what was there before.
        byHand += connected.filter { key, url in
            originals[key] == nil && url.map { WallpaperOriginals.isOurs($0, ourFolders) } == true
        }.keys
        later.sort()
        byHand.sort()
    }
}

extension AppSettings {
    /// The user has said whether the Mac wallpaper may show the village.
    public mutating func answerWallpaper(sync: Bool) {
        wallpaperAnswered = true
        wallpaperSync = sync
        if sync { pendingWallpaperRestores = [] }
    }

    /// True for someone who finished the guide before it asked about the wallpaper, or left it without an answer.
    public var asksAboutWallpaper: Bool { onboardingShown && !wallpaperAnswered && wallpaperSync }

    /// Whether the wallpaper shows the village.
    public var wallpaperMatches: Bool { wallpaperAnswered && wallpaperSync }

    public func needsNewWallpaper(since old: AppSettings) -> Bool {
        guard wallpaperMatches else { return false }
        return !old.wallpaperMatches || skyMode != old.skyMode || dockPlacement != old.dockPlacement || screens != old.screens
    }
}

// MARK: Files

public enum WallpaperFile {
    /// Two names take turns, because macOS does not notice when the picture it shows has changed.
    /// `current` is the wallpaper on screen, `last` the name used last.
    public static func next(key: String, current: URL?, last: String?) -> String {
        let a = "\(key)-a.png", b = "\(key)-b.png"
        let used = [a, b].contains(current?.lastPathComponent) ? current?.lastPathComponent : last
        return used == a ? b : a
    }
}
