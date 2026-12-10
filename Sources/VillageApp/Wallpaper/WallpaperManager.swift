import AppKit
import ImageIO
import os
import UniformTypeIdentifiers
import VillageCore

/// Keeps the Mac's own wallpaper looking like the village, for Mission Control, the lock screen and the time
/// after quitting, and gives the user's own wallpaper back.
@MainActor
final class WallpaperManager: ObservableObject {
    struct Screen {
        var key: String
        var screen: NSScreen
        var content: ScreenContent
        /// Nil when the screen is switched off.
        var view: VillageView?
        var sky: SkyPhase?
    }

    struct Named: Identifiable, Equatable {
        var key: String
        var name: String
        var id: String { key }
    }

    nonisolated private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "wallpaper")

    /// Whether the app could put back the wallpapers of the moment.
    @Published private(set) var isRestorable = false
    /// Screens that show the village but keep their wallpaper, as the user has not agreed to lose it there.
    @Published private(set) var leftAlone: [Named] = []
    @Published private(set) var canRestore = false
    /// Names of screens whose wallpaper the user has to choose again.
    @Published var byHand: [String] = []

    /// `byHand` has changed without the user having just asked for it.
    var onByHand: (() -> Void)?

    private let game: GameController
    private let development: DevelopmentRun
    /// Where the pictures go. Nil writes none: a development run keeps out of the usual folder.
    private let folder: URL?
    private let ourFolders: [URL]
    private var screens: [Screen] = []
    private var policy = SnapshotPolicy()
    private var agreed = WallpaperAgreements()
    private var seen: Set<String> = []
    private var lastFile: [String: String] = [:]
    private var waiting: String?
    private var refreshing = false
    private var timer: Timer?
    private var checked: (settings: AppSettings, screens: [String: ScreenContent])?

    /// `standInFolder` is where a development run may write its pictures.
    init(game: GameController, development: DevelopmentRun, usualFolder: URL, standInFolder: URL?) {
        self.game = game
        self.development = development
        folder = standInFolder ?? (development.dataDirectoryOverridden || development.demo ? nil : usualFolder)
        ourFolders = [usualFolder, standInFolder].compactMap { $0 }
    }

    func start() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPending() }
        }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        waiting = nil
        screens = []
    }

    // MARK: When

    /// Tells which screens are connected and what they show. Safe to call often.
    func update(_ new: [Screen]) {
        let before = Dictionary(screens.map { ($0.key, $0.sky) }, uniquingKeysWith: { a, _ in a })
        screens = new
        if !game.settings.wallpaperMatches { agreed.keep(only: []) }
        restorePending()
        let contents = Dictionary(new.map { ($0.key, $0.content) }, uniquingKeysWith: { a, _ in a })
        if checked?.settings != game.settings || checked?.screens != contents { check() }
        checked = (game.settings, contents)
        let fresh = Set(new.filter { $0.view != nil }.map(\.key)).subtracting(seen)
        seen.formUnion(fresh)
        if !fresh.isEmpty {
            note(.launch)
        } else if new.contains(where: { s in before[s.key].map { $0 != nil && s.sky != nil && $0 != s.sky } ?? false }) {
            note(.skyPhaseChanged)
        }
    }

    /// The picture may be out of date.
    func note(_ reason: SnapshotReason) {
        guard !targets.isEmpty, policy.shouldRefresh(reason, now: Date()) else { return }
        refreshSoon("\(reason)")
    }

    private func refreshPending() {
        guard !targets.isEmpty, policy.duePending(now: Date()) else { return }
        refreshSoon("had to wait")
    }

    /// Screens whose wallpaper is to be matched (or, in development, talked about).
    private var targets: [Screen] {
        screens.filter { screen in
            guard screen.view != nil else { return false }
            if case .leaveAlone = decide(.match, screen) { return false }
            return true
        }
    }

    /// At most one refresh at a time; what comes up meanwhile leads to one more.
    private func refreshSoon(_ reason: String) {
        waiting = waiting ?? reason
        guard !refreshing else { return }
        refreshing = true
        Task {
            while let reason = waiting {
                waiting = nil
                await refresh(reason)
            }
            refreshing = false
            check()
        }
    }

    private func refresh(_ reason: String) async {
        let keys = targets.map(\.key)
        agreed.keep(only: keys)
        let started = agreed.screens
        let settings = withOriginals(game.settings)
        if settings != game.settings { game.settings = settings }
        let recorded = await game.settingsSaved()

        for key in keys {
            defer { agreed.attempted(key, since: started) }
            guard let target = targets.first(where: { $0.key == key }),
                  let picture = target.view?.picture(scale: target.screen.backingScaleFactor) else { continue }
            let detail = "\(reason), \(picture.width)x\(picture.height)"
            var file: URL?
            if let folder {
                let name = WallpaperFile.next(key: key, current: current(target.screen), last: lastFile[key])
                lastFile[key] = name
                let url = folder.appendingPathComponent(name)
                let error = await Task.detached(priority: .utility) { Self.write(picture, to: url) }.value
                if let error {
                    Self.log.error("\(key, privacy: .public): no picture (\(error, privacy: .public))")
                    continue
                }
                file = url
            }
            // Much can have happened while the picture was being written.
            guard let target = targets.first(where: { $0.key == key }) else { continue }
            if case .change = decide(.match, target) {
                guard recorded, toRecord(target, game.settings) == nil else {
                    Self.log.error("\(key, privacy: .public): left alone, its wallpaper is not on record")
                    continue
                }
            }
            setWallpaper(file, .match, on: target, detail)
        }
    }

    // MARK: Originals

    /// Writes down the wallpapers the user has now, for screens that are about to change.
    private func withOriginals(_ settings: AppSettings) -> AppSettings {
        var settings = settings
        for target in targets where decide(.match, target).obstacle == nil {
            if let url = toRecord(target, settings) { settings.originalWallpapers[target.key] = url }
        }
        return settings
    }

    private func toRecord(_ target: Screen, _ settings: AppSettings) -> URL? {
        WallpaperOriginals.toRecord(current: current(target.screen), recorded: settings.originalWallpapers[target.key],
                                    ourFolders: ourFolders)
    }

    /// Looks again at what the screens have for a wallpaper: the user can change it at any time.
    func check() {
        let restorable = WallpaperOriginals.allRestorable(
            shown.map { (current($0.screen), game.settings.originalWallpapers[$0.key]) },
            ourFolders: ourFolders, fileExists: Self.fileExists)
        if restorable != isRestorable { isRestorable = restorable }

        let keys = Set(shown.filter { decide(.match, $0).obstacle == .notAgreed }.map(\.key))
        let alone = NSScreen.connected().filter { keys.contains($0.key) }.map { Named(key: $0.key, name: $0.name) }
        if alone != leftAlone {
            leftAlone = alone
            for screen in alone { Self.log.notice("\(screen.key, privacy: .public): wallpaper left alone, cannot be restored") }
        }

        let work = restorePlan().hasWork(pending: game.settings.pendingWallpaperRestores)
        if work != canRestore { canRestore = work }
    }

    private var shown: [Screen] { screens.filter { $0.content != .off } }

    // MARK: Consent

    /// Whether switching on would replace a wallpaper the user has not agreed to lose.
    var needsConsent: Bool {
        shown.contains { kind($0) == .unrestorable }
    }

    /// The user wants every screen of the moment matched. False when that turns out to cost a wallpaper the
    /// user had not been warned about: then the warning shows now, and the question stands.
    func match() -> Bool {
        let warned = !isRestorable
        check()
        guard isRestorable || warned else { return false }
        match(shown)
        return true
    }

    /// The same for a screen that had been left alone; unless matching has been switched off since.
    func match(alsoOn key: String) {
        if game.settings.wallpaperMatches { match(shown.filter { $0.key == key }) }
    }

    private func match(_ screens: [Screen]) {
        agreed.agree(on: Dictionary(screens.map { ($0.key, kind($0)) }, uniquingKeysWith: { a, _ in a }))
        if game.settings.wallpaperMatches {
            note(.settingsChanged)
        } else {
            game.settings.answerWallpaper(sync: true)   // which leads to a new picture
        }
    }

    // MARK: Restoring

    private func restorePlan() -> RestorePlan {
        RestorePlan(originals: game.settings.originalWallpapers,
                    connected: Dictionary(screens.map { ($0.key, current($0.screen)) }, uniquingKeysWith: { a, _ in a }),
                    ourFolders: ourFolders, fileExists: Self.fileExists)
    }

    /// Stops matching, puts back what can be put back, and tells in `byHand` what cannot.
    func restoreOriginals() {
        let plan = restorePlan()
        game.settings.beginRestore(plan)
        carryOut(plan)
        Self.log.notice("restoring: \(plan.now.count) now, \(plan.later.count) later, \(plan.byHand.count) by hand")
        check()
    }

    /// Screens that were not connected when the user asked for the originals back.
    private func restorePending() {
        for target in screens where game.settings.pendingWallpaperRestores.contains(target.key) {
            guard let now = current(target.screen) else { continue }   // not known yet
            let original = game.settings.originalWallpapers[target.key]
            let plan = RestorePlan(originals: original.map { [target.key: $0] } ?? [:], connected: [target.key: now],
                                   ourFolders: ourFolders, fileExists: Self.fileExists)
            if plan.now.isEmpty { game.settings.endRestore(target.key, restored: false) }
            carryOut(plan)
            if !byHand.isEmpty { onByHand?() }
        }
    }

    private func carryOut(_ plan: RestorePlan) {
        var left = plan.byHand
        for (key, url) in plan.now {
            let target = screens.first { $0.key == key }
            let restored = target.map { setWallpaper(url, .restore, on: $0, "restore") } ?? false
            game.settings.endRestore(key, restored: restored)
            if !restored { left.append(key) }
        }
        guard !left.isEmpty else { return }
        let names = Dictionary(NSScreen.connected().map { ($0.key, $0.name) }, uniquingKeysWith: { a, _ in a })
        byHand = Set(left.compactMap { names[$0] }).sorted()
    }

    static func openWallpaperSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
    }

    // MARK: The wallpaper itself

    private func decide(_ purpose: WallpaperDecision.Purpose, _ target: Screen) -> WallpaperDecision {
        let settings = game.settings
        return .decide(purpose, answered: settings.wallpaperAnswered, sync: settings.wallpaperSync,
                       dataDirectoryOverridden: development.dataDirectoryOverridden, demo: development.demo,
                       content: target.content, current: kind(target),
                       agreed: agreed.screens.contains(target.key))
    }

    private func kind(_ target: Screen) -> CurrentWallpaper {
        CurrentWallpaper(current(target.screen), ourFolders: ourFolders, fileExists: Self.fileExists)
    }

    private func current(_ screen: NSScreen) -> URL? {
        NSWorkspace.shared.desktopImageURL(for: screen)
    }

    /// The only place that changes a wallpaper of this Mac. Returns false when it did not work.
    @discardableResult
    private func setWallpaper(_ url: URL?, _ purpose: WallpaperDecision.Purpose, on target: Screen, _ detail: String) -> Bool {
        let key = target.key
        switch decide(purpose, target) {
        case .dryRun(let obstacle):
            let verdict = obstacle.map { "would leave it alone, \($0.rawValue)" } ?? "would change it"
            Self.log.notice("dry run: \(key, privacy: .public): \(detail, privacy: .public), \(verdict, privacy: .public)")
            return false   // or a restore would count, and a real record be forgotten
        case .leaveAlone(let obstacle):
            Self.log.notice("\(key, privacy: .public): left alone, \(obstacle.rawValue, privacy: .public)")
            return false
        case .change:
            guard let url else { return false }
            // Ours is exactly as big as the screen. For the user's own, filling the screen is what macOS does by itself.
            let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                .allowClipping: true,
            ]
            do {
                try NSWorkspace.shared.setDesktopImageURL(url, for: target.screen, options: options)
                Self.log.notice("\(key, privacy: .public): changed, \(detail, privacy: .public)")
                return true
            } catch {
                let e = error as NSError
                Self.log.error("\(key, privacy: .public): not changed (\(e.domain, privacy: .public) \(e.code))")
                return false
            }
        }
    }

    // MARK: Files

    nonisolated private static func fileExists(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && !isDirectory.boolValue
    }

    /// Returns what went wrong.
    nonisolated private static func write(_ picture: VillagePicture, to url: URL) -> String? {
        guard let image = picture.render() else { return "drawing" }
        let data = NSMutableData()
        guard let out = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return "PNG" }
        CGImageDestinationAddImage(out, image, nil)
        guard CGImageDestinationFinalize(out) else { return "PNG" }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return nil
        } catch {
            let e = error as NSError
            return "\(e.domain) \(e.code)"   // a description can contain a path
        }
    }
}

#if DEBUG
extension WallpaperManager {
    /// For looking at the windows.
    func pretend(isRestorable: Bool, leftAlone: [Named] = [], canRestore: Bool = false) {
        self.isRestorable = isRestorable
        self.leftAlone = leftAlone
        self.canRestore = canRestore
    }
}
#endif
