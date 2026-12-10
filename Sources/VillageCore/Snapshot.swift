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

    /// That a variable is there is enough, whatever it says. A release knows no development runs.
    public init(environment: [String: String]) {
        #if DV_RELEASE
        dataDirectoryOverridden = false
        demo = false
        #else
        dataDirectoryOverridden = environment["DV_DATA_DIR"] != nil
        demo = environment.keys.contains { $0.hasPrefix("DV_DEMO") }
        #endif
    }
}

/// What a screen has for a wallpaper at the moment.
public enum CurrentWallpaper: Equatable, Sendable {
    /// A picture of the village.
    case ours
    /// The user's own, and the app can put it back.
    case restorable
    /// The user's own, and only the user can bring it back.
    case unrestorable
    /// macOS does not say.
    case unknown

    public init(_ url: URL?, ourFolders: [URL], fileExists: (URL) -> Bool) {
        guard let url else { self = .unknown; return }
        if WallpaperOriginals.isOurs(url, ourFolders) {
            self = .ours
        } else {
            self = WallpaperRestorability.isRestorable(url, fileExists: fileExists) ? .restorable : .unrestorable
        }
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
        /// It could not be restored, and the user has not agreed to lose it on this screen.
        case notAgreed
        case unknownWallpaper
        /// There is nothing of ours to take away.
        case notOurs
    }

    case change
    /// Development: only say what would have been done. With an obstacle, that is nothing.
    case dryRun(Obstacle?)
    case leaveAlone(Obstacle)

    /// `agreed`: the user accepts that this screen's wallpaper cannot be restored.
    public static func decide(_ purpose: Purpose, answered: Bool, sync: Bool, dataDirectoryOverridden: Bool,
                              demo: Bool, content: ScreenContent, current: CurrentWallpaper,
                              agreed: Bool) -> WallpaperDecision {
        let obstacle: Obstacle? = switch purpose {
        case _ where !answered: .notAnswered
        case .match where !sync: .syncOff
        case .match where content == .off: .screenOff
        case .match where current == .unknown: .unknownWallpaper
        case .match where current == .unrestorable && !agreed: .notAgreed
        case .restore where sync: .syncOn
        case .restore where current != .ours: .notOurs
        default: nil
        }
        if dataDirectoryOverridden || demo { return .dryRun(obstacle) }
        return obstacle.map { .leaveAlone($0) } ?? .change
    }

    /// Nil when it is, or would be, changed.
    public var obstacle: Obstacle? {
        switch self {
        case .change: nil
        case .dryRun(let obstacle): obstacle
        case .leaveAlone(let obstacle): obstacle
        }
    }
}

/// Where the user has agreed to lose a wallpaper that cannot be restored. Kept in memory only, and good for
/// one attempt: the yes is about the wallpaper of the moment.
public struct WallpaperAgreements: Sendable {
    public private(set) var screens: Set<String> = []

    public init() {}

    /// `wallpapers` is what the screens in question have at the moment.
    public mutating func agree(on wallpapers: [String: CurrentWallpaper]) {
        screens.formUnion(wallpapers.filter { $0.value == .unrestorable }.keys)
    }

    /// Whether or not it worked. `since`: the agreements there were when the attempt began; a later one stands.
    public mutating func attempted(_ key: String, since started: Set<String>) {
        if started.contains(key) { screens.remove(key) }
    }

    public mutating func keep(only keys: [String]) {
        screens.formIntersection(keys)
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
    /// What to write down before a change: the wallpaper on screen. Nil when that is on record already or is a
    /// picture of ours, so the record stands.
    public static func toRecord(current: URL?, recorded: URL?, ourFolders: [URL]) -> URL? {
        guard let current, current != recorded, !isOurs(current, ourFolders) else { return nil }
        return current
    }

    /// Whether the app could bring back what these screens had: what they show now or, where that is ours,
    /// what was recorded. No screens, no promise.
    public static func allRestorable(_ screens: [(current: URL?, recorded: URL?)], ourFolders: [URL],
                                     fileExists: (URL) -> Bool) -> Bool {
        !screens.isEmpty && screens.allSatisfy { screen in
            let isMatched = screen.current.map { isOurs($0, ourFolders) } ?? false
            let original = isMatched ? screen.recorded : screen.current
            return CurrentWallpaper(original, ourFolders: ourFolders, fileExists: fileExists) == .restorable
        }
    }

    public static func isOurs(_ url: URL, _ ourFolders: [URL]) -> Bool {
        let path = url.standardizedFileURL.path.lowercased()
        return ourFolders.contains { path.hasPrefix($0.standardizedFileURL.path.lowercased() + "/") }
    }
}

/// How to go back to the wallpapers the user had. All lists hold screen keys, sorted. A connected screen that
/// does not show a picture of ours is in none of them: the user has chosen something else there.
public struct RestorePlan: Equatable, Sendable {
    public var now: [String: URL] = [:]
    /// Screens that are not connected.
    public var later: [String] = []
    /// Only the user can bring these back.
    public var byHand: [String] = []

    /// `connected` holds what each connected screen shows at the moment.
    public init(originals: [String: URL], connected: [String: URL?], ourFolders: [URL], fileExists: (URL) -> Bool) {
        for (key, url) in connected {
            guard let url, WallpaperOriginals.isOurs(url, ourFolders) else { continue }
            if let original = originals[key],
               CurrentWallpaper(original, ourFolders: ourFolders, fileExists: fileExists) == .restorable {
                now[key] = original
            } else {
                byHand.append(key)
            }
        }
        later = originals.keys.filter { !connected.keys.contains($0) }.sorted()
        byHand.sort()
    }

    /// `pending`: screens that have been promised their wallpaper already.
    public func hasWork(pending: [String]) -> Bool {
        !now.isEmpty || !byHand.isEmpty || later.contains { !pending.contains($0) }
    }
}

extension AppSettings {
    /// The user has said whether the Mac wallpaper may show the village.
    public mutating func answerWallpaper(sync: Bool) {
        wallpaperAnswered = true
        wallpaperSync = sync
        if sync { pendingWallpaperRestores = [] }
    }

    /// Stops matching. What is put back is forgotten with `endRestore`, and nothing else is.
    public mutating func beginRestore(_ plan: RestorePlan) {
        answerWallpaper(sync: false)
        pendingWallpaperRestores = plan.later
    }

    /// The screen has had its try. Its record goes only if its wallpaper is back: perhaps it works next time.
    public mutating func endRestore(_ key: String, restored: Bool) {
        pendingWallpaperRestores.removeAll { $0 == key }
        if restored { originalWallpapers[key] = nil }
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
