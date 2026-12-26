import Foundation

/// The wallpaper of one connected display.
public struct DisplayWallpaper: Equatable, Sendable {
    public var key: String
    /// What macOS says it shows. A few seconds after a change it may still be the old one.
    public var url: URL?
    /// Whether the village, or only its sky, is on this display.
    public var isShown: Bool

    public init(key: String, url: URL?, isShown: Bool) {
        self.key = key
        self.url = url
        self.isShown = isShown
    }
}

/// A display as it was when it was last connected.
public struct SeenDisplay: Codable, Equatable, Sendable {
    /// For telling people which one it is.
    public var name: String
    public var wallpaper: URL
    public var look: WallpaperLook?
    /// Whether the village, or only its sky, was on it.
    public var isShown: Bool
    /// Wallpapers were changed since, with this one on record: it may be gone already.
    public var mayBeCovered: Bool

    public init(name: String, wallpaper: URL, look: WallpaperLook? = nil, isShown: Bool, mayBeCovered: Bool = false) {
        self.name = name
        self.wallpaper = wallpaper
        self.look = look
        self.isShown = isShown
        self.mayBeCovered = mayBeCovered
    }
}

public enum WallpaperDecision: Equatable, Sendable {
    public enum Obstacle: Equatable, Sendable {
        case notAnswered, syncOff, syncOn, screenOff
        /// The display shows nothing that it got from us.
        case nothingToPutBack
        /// These displays might lose a wallpaper the user has not agreed to lose.
        case stopped(by: [String])
    }

    case change
    /// Development: only say what would have been done. With an obstacle, that is nothing.
    case dryRun(Obstacle?)
    case leaveAlone(Obstacle)

    /// Nil when it is, or would be, changed.
    public var obstacle: Obstacle? {
        switch self {
        case .change: nil
        case .dryRun(let obstacle): obstacle
        case .leaveAlone(let obstacle): obstacle
        }
    }
}

public enum RestoreStep: Equatable, Sendable {
    case putBack(String, URL)
    /// There is something to put back, but these displays stand in the way.
    case stopped(by: [String])
    /// All that could be done has been done.
    case finished
    case nothing
}

/// Everything that decides what happens to the wallpapers of this Mac. Changing the wallpaper of one display can
/// change those of all the others too (macOS 27 was seen doing it), so the rules always look at all of them, and at
/// what is known of those that are not connected.
public struct WallpaperRules {
    /// All that are connected.
    public var displays: [DisplayWallpaper]
    public var settings: AppSettings
    public var development: DevelopmentRun
    /// The wallpapers, by display, the user has agreed to lose. They are good for one attempt.
    public var agreed: [String: URL]
    /// The displays that are being put back, and how often each has been tried.
    public var tries: [String: Int]

    private let ourFolders: [URL]
    private let fileExists: (URL) -> Bool
    private let fileIsPending: (URL) -> Bool

    public init(displays: [DisplayWallpaper], settings: AppSettings, development: DevelopmentRun, agreed: [String: URL],
                tries: [String: Int] = [:], ourFolders: [URL], fileExists: @escaping (URL) -> Bool,
                fileIsPending: @escaping (URL) -> Bool = { _ in false }) {
        self.displays = displays
        self.settings = settings
        self.development = development
        self.agreed = agreed
        self.tries = tries
        self.ourFolders = ourFolders
        self.fileExists = fileExists
        self.fileIsPending = fileIsPending
    }

    /// The pictures that `fileExists` can be asked about.
    public var files: Set<URL> {
        let urls = displays.compactMap(\.url) + settings.originalWallpapers.values + settings.seenDisplays.values.map(\.wallpaper)
        return Set(urls.filter { url in
            var asks = false
            _ = CurrentWallpaper(url, ourFolders: ourFolders) { _ in asks = true; return true }
            return asks
        })
    }

    // MARK: May it be changed?

    /// Whether `target` may show the village.
    public func mayMatch(_ target: String) -> WallpaperDecision {
        decision(!settings.wallpaperAnswered ? .notAnswered
            : !settings.wallpaperSync ? .syncOff
            : !displays.contains { $0.key == target && $0.isShown } ? .screenOff
            : obstacle(changing: target))
    }

    /// Whether `target` may get its own wallpaper back.
    public func mayRestore(_ target: String) -> WallpaperDecision {
        decision(!settings.wallpaperAnswered ? .notAnswered
            : settings.wallpaperSync ? .syncOn
            : !displays.contains { $0.key == target && needsPuttingBack($0) } ? .nothingToPutBack
            : obstacle(changing: target))
    }

    private func decision(_ obstacle: WallpaperDecision.Obstacle?) -> WallpaperDecision {
        if development.dataDirectoryOverridden || development.demo { return .dryRun(obstacle) }
        return obstacle.map { .leaveAlone($0) } ?? .change
    }

    private func obstacle(changing target: String) -> WallpaperDecision.Obstacle? {
        let stoppers = stoppers(changing: target)
        return stoppers.isEmpty ? nil : .stopped(by: stoppers)
    }

    private func stoppers(changing target: String) -> [String] {
        (displays.filter { !passes($0, changing: target) }.map(\.key)
            + unplugged.filter { !passes($0.key, $0.value) }.map(\.key)).sorted()
    }

    /// Whether the change of `target` may reach this display.
    private func passes(_ display: DisplayWallpaper, changing target: String) -> Bool {
        guard let url = display.url else { return false }
        let kind = kind(url)
        if kind == .ours || isSame(url, agreed[display.key]) { return true }
        if kind == .restorable && display.isShown { return true }
        if display.key != target && settings.unreachedDisplays.contains(display.key) { return true }
        // Put there by this restore, which can do it again.
        guard isPending(display), tries[display.key] != nil else { return false }
        return isMisplaced(display) || kind == .restorable && hasItsOwn(display)
    }

    /// The same for a display that is not connected.
    private func passes(_ key: String, _ seen: SeenDisplay) -> Bool {
        let kind = kind(seen.wallpaper)
        return seen.mayBeCovered || kind == .ours || kind == .restorable && seen.isShown
            || isSame(seen.wallpaper, agreed[key]) || settings.unreachedDisplays.contains(key)
    }

    /// Displays that keep the village from some display it is on.
    public var matchStoppers: [String] {
        Set(displays.filter(\.isShown).flatMap { stoppers(changing: $0.key) }).sorted()
    }

    /// Displays that keep an original from being put back.
    public var restoreStoppers: [String] {
        var copy = self
        if case .stopped(let keys) = copy.nextRestore() { return keys }
        return []
    }

    // MARK: What the user is asked

    /// Displays whose own wallpaper the app could not bring back: what they show now or, where that is ours, what
    /// was recorded. Of those that are not connected, only the ones that still have something to lose.
    public var byHand: [String] {
        let connected = displays.filter { display in
            let own = kind(display.url) == .ours ? settings.originalWallpapers[display.key] : display.url
            return kind(own) != .restorable
        }.map(\.key)
        let others = unplugged.filter { !$0.value.mayBeCovered && kind($0.value.wallpaper) == .unrestorable }.map(\.key)
        return (connected + others).sorted()
    }

    /// What a yes covers: the wallpapers of the moment.
    public var agreement: [String: URL] {
        Dictionary(displays.compactMap { d in d.url.map { (d.key, $0) } } + unplugged.map { ($0.key, $0.value.wallpaper) },
                   uniquingKeysWith: { a, _ in a })
    }

    // MARK: Displays that are not connected

    private var unplugged: [String: SeenDisplay] {
        settings.seenDisplays.filter { key, _ in !displays.contains { $0.key == key } }
    }

    /// What to remember of the connected displays, in case they are unplugged. Not to be asked right after a change,
    /// when macOS may still say what was there before.
    public func seeing(names: [String: String], looks: [String: WallpaperLook]) -> [String: SeenDisplay] {
        var seen = settings.seenDisplays
        for display in displays {
            guard let url = display.url else { continue }
            seen[display.key] = SeenDisplay(name: names[display.key] ?? display.key, wallpaper: url,
                                            look: looks[display.key], isShown: display.isShown)
        }
        return seen
    }

    // MARK: Before a change

    /// Wallpapers to write down, as a change might reach them. They replace older records: what is on screen is
    /// what the user has now.
    public var toRecord: [String: URL] {
        var new: [String: URL] = [:]
        for display in displays where kind(display.url) != .ours && !hasItsOwn(display) && !isMisplaced(display) {
            new[display.key] = display.url
        }
        for (key, seen) in unplugged where !seen.mayBeCovered && kind(seen.wallpaper) != .ours {
            let display = DisplayWallpaper(key: key, url: seen.wallpaper, isShown: seen.isShown)
            // Unplugged in the middle of a restore, it may have been given that of another display.
            if hasItsOwn(display) || isPending(display) && showsAnothers(display) { continue }
            new[key] = seen.wallpaper
        }
        return new
    }

    /// The settings once all that is written down, and how each is shown: `looks`, by display, as far as macOS says.
    public func recording(_ looks: [String: WallpaperLook]) -> AppSettings {
        var new = settings
        new.originalWallpapers.merge(toRecord) { $1 }
        let unplugged = unplugged
        for key in toRecord.keys {
            new.originalWallpaperLooks[key] = unplugged[key].map(\.look) ?? looks[key]
        }
        // The user may have changed only that since. While restoring, it may be that of another display.
        if settings.wallpaperSync {
            for display in displays where hasItsOwn(display) {
                if let look = looks[display.key] { new.originalWallpaperLooks[display.key] = look }
            }
        }
        return new
    }

    // MARK: After a change

    /// Takes in what a look a few seconds after a change teaches. `before` is what was there right before it.
    public mutating func learn(from before: [DisplayWallpaper], changing target: String, to url: URL) {
        for key in unplugged.keys { settings.seenDisplays[key]?.mayBeCovered = true }
        // Where the change cannot be seen yet, it does not say anything that it cannot be seen elsewhere.
        let isSeen = displays.contains { $0.key == target && isSame($0.url, url) }
        for display in displays where display.key != target {
            guard let now = display.url, let old = before.first(where: { $0.key == display.key })?.url,
                  !isSame(old, url) else { continue }
            if isSame(now, url) {
                settings.unreachedDisplays.removeAll { $0 == display.key }
                if !settings.wallpaperSync {
                    settings.addPendingRestores([display.key])
                    tries[display.key] = tries[display.key] ?? 0
                }
            } else if isSeen, isSame(now, old), kind(now) != .ours, !settings.unreachedDisplays.contains(display.key) {
                settings.unreachedDisplays = (settings.unreachedDisplays + [display.key]).sorted()
            }
        }
    }

    /// Displays that were thought out of reach, but show a picture made for another one.
    public var reachedDisplays: [String] {
        displays.filter { display in
            guard let url = display.url, settings.unreachedDisplays.contains(display.key) else { return false }
            return kind(url) == .ours && !WallpaperFile.names(display.key).contains(url.lastPathComponent)
        }.map(\.key).sorted()
    }

    // MARK: Restoring

    /// Whether there is anything to restore that has not been asked for already.
    public var canRestore: Bool {
        displays.contains { kind($0.url) == .ours && !isPending($0) }
            || settings.originalWallpapers.keys.contains { key in
                !displays.contains { $0.key == key } && !settings.pendingWallpaperRestores.contains(key)
            }
    }

    /// The settings once the user wants the originals back. Matching stops.
    public var startingRestore: AppSettings {
        var new = settings
        new.answerWallpaper(sync: false)
        new.addPendingRestores(Array(settings.originalWallpapers.keys))
        new.addPendingRestores(displays.filter { kind($0.url) == .ours }.map(\.key))
        return new
    }

    /// Every display gets two tries: putting back the next one may have changed it again.
    public mutating func nextRestore() -> RestoreStep {
        guard !settings.wallpaperSync, displays.contains(where: { isPending($0) && $0.url != nil }) else { return .nothing }
        let wrong = displays.filter(needsPuttingBack)
        for display in wrong { tries[display.key] = tries[display.key] ?? 0 }
        let next = wrong.filter { !awaitsFile($0) && tries[$0.key, default: 0] < 2 && kind(settings.originalWallpapers[$0.key]) == .restorable }
            .min { (tries[$0.key, default: 0], $0.key) < (tries[$1.key, default: 0], $1.key) }
        guard let next, let original = settings.originalWallpapers[next.key] else {
            return displays.contains { isPending($0) && $0.url != nil && !awaitsFile($0) } ? .finished : .nothing
        }
        let stoppers = stoppers(changing: next.key)
        guard stoppers.isEmpty else { return .stopped(by: stoppers) }
        tries[next.key, default: 0] += 1
        return .putBack(next.key, original)
    }

    /// Only a wallpaper that is seen to be back is forgotten. `byHand` is up to the user: also where `tries` does not
    /// say, as after quitting, whether another display's wallpaper came with the restore.
    public func finishingRestore() -> (settings: AppSettings, byHand: [String]) {
        var new = settings, byHand: [String] = []
        for display in displays where isPending(display) && display.url != nil && !awaitsFile(display) {
            new.pendingWallpaperRestores.removeAll { $0 == display.key }
            if needsPuttingBack(display) || showsAnothers(display) {
                byHand.append(display.key)
            } else if hasItsOwn(display) {
                new.originalWallpapers[display.key] = nil
                new.originalWallpaperLooks[display.key] = nil
            }
        }
        return (new, byHand.sorted())
    }

    // MARK: One display

    private func kind(_ url: URL?) -> CurrentWallpaper {
        CurrentWallpaper(url, ourFolders: ourFolders, fileExists: fileExists)
    }

    private func isPending(_ display: DisplayWallpaper) -> Bool {
        settings.pendingWallpaperRestores.contains(display.key)
    }

    /// Leave its request intact until the lookup answers, even if its caller has stopped waiting.
    private func awaitsFile(_ display: DisplayWallpaper) -> Bool {
        needsPuttingBack(display) && settings.originalWallpapers[display.key].map(fileIsPending) == true
    }

    private func hasItsOwn(_ display: DisplayWallpaper) -> Bool {
        isSame(display.url, settings.originalWallpapers[display.key])
    }

    /// It shows what belongs to another display and can have been put up by a restore.
    private func showsAnothers(_ display: DisplayWallpaper) -> Bool {
        WallpaperRestorability.isRestorable(display.url) && !hasItsOwn(display)
            && settings.originalWallpapers.contains { $0.key != display.key && isSame($0.value, display.url) }
    }

    /// It is being put back, and a change of another display has reached it. Anything else that is not ours is the
    /// user's choice.
    private func isMisplaced(_ display: DisplayWallpaper) -> Bool {
        isPending(display) && tries[display.key] != nil && showsAnothers(display)
    }

    private func needsPuttingBack(_ display: DisplayWallpaper) -> Bool {
        isPending(display) && (kind(display.url) == .ours || isMisplaced(display))
    }

    private func isSame(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b else { return false }
        return a == b || a.isFileURL && b.isFileURL && a.standardizedFileURL.path == b.standardizedFileURL.path
    }
}

extension AppSettings {
    fileprivate mutating func addPendingRestores(_ keys: [String]) {
        pendingWallpaperRestores = Set(pendingWallpaperRestores).union(keys).sorted()
    }
}
