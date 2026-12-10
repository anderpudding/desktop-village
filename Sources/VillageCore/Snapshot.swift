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

/// What a wallpaper is to the app.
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
        let path = url.standardizedFileURL.path.lowercased()
        if ourFolders.contains(where: { path.hasPrefix($0.standardizedFileURL.path.lowercased() + "/") }) {
            self = .ours
        } else {
            self = WallpaperRestorability.isRestorable(url, fileExists: fileExists) ? .restorable : .unrestorable
        }
    }
}

// MARK: The user's own wallpaper

/// How macOS shows a picture that is not as big as the screen. Nil where it does not say.
public struct WallpaperLook: Codable, Equatable, Sendable {
    /// An NSImageScaling.
    public var scaling: UInt?
    /// Whether the picture fills the screen, even if that cuts something off.
    public var clips: Bool?
    /// The color around it: sRGB red, green, blue and alpha.
    public var fill: [Double]?

    public init(scaling: UInt?, clips: Bool?, fill: [Double]?) {
        self.scaling = scaling
        self.clips = clips
        self.fill = fill
    }
}

public enum WallpaperRestorability {
    /// Whether setting this picture again gives the same wallpaper. For wallpapers that move or come from
    /// macOS itself, the system only tells us a picture that stands in for them, and for pictures that take turns
    /// perhaps their folder.
    public static func isRestorable(_ url: URL?) -> Bool {
        guard let url, url.isFileURL, !url.hasDirectoryPath, url.pathExtension.lowercased() != "madesktop" else { return false }
        return !url.standardizedFileURL.path.lowercased().hasPrefix("/system/library/")
    }

    /// The same, for a picture that has to be there still.
    public static func isRestorable(_ url: URL?, fileExists: (URL) -> Bool) -> Bool {
        guard let url, isRestorable(url) else { return false }
        return fileExists(url)
    }
}

extension AppSettings {
    /// The user has said whether the Mac wallpaper may show the village.
    public mutating func answerWallpaper(sync: Bool) {
        wallpaperAnswered = true
        wallpaperSync = sync
        if sync { pendingWallpaperRestores = [] }
    }

    /// The question was closed without an answer. That is a no, unless it has been answered before.
    public mutating func dismissWallpaperQuestion() {
        if !wallpaperAnswered { answerWallpaper(sync: false) }
    }

    /// Whether to ask without being asked to: once, and not before the user has let the village see the trash.
    public func asksAboutWallpaper(canReadTrash: Bool) -> Bool {
        canReadTrash && onboardingShown && !wallpaperAnswered && wallpaperSync
    }

    /// Whether the wallpaper shows the village.
    public var wallpaperMatches: Bool { wallpaperAnswered && wallpaperSync }

    public func needsNewWallpaper(since old: AppSettings) -> Bool {
        guard wallpaperMatches else { return false }
        return !old.wallpaperMatches || skyMode != old.skyMode || dockPlacement != old.dockPlacement || screens != old.screens
    }
}

// MARK: Files

public enum WallpaperFile {
    public static func names(_ key: String) -> [String] { ["\(key)-a.png", "\(key)-b.png"] }

    /// Two names take turns, because macOS does not notice when the picture it shows has changed.
    /// `current` is the wallpaper on screen, `last` the name used last.
    public static func next(key: String, current: URL?, last: String?) -> String {
        let names = names(key), a = names[0], b = names[1]
        let used = names.contains(current?.lastPathComponent ?? "") ? current?.lastPathComponent : last
        return used == a ? b : a
    }
}
