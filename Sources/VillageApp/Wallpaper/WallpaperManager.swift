import AppKit
import ImageIO
import os
import UniformTypeIdentifiers
import VillageCore

/// Keeps the Mac's own wallpaper looking like the village, for Mission Control, the lock screen and the time
/// after quitting, and gives the user's own wallpapers back. What may be done is up to `WallpaperRules`.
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

    /// Displays whose own wallpaper the app could not bring back.
    @Published private(set) var notRestorable: [Named] = []
    /// Displays that keep the app from changing wallpapers: the user has to agree first.
    @Published private(set) var stoppedBy: [Named] = []
    /// The same, but macOS does not say what their wallpaper is, so agreeing would not help.
    @Published private(set) var unreadable: [Named] = []
    @Published private(set) var canRestore = false
    /// Names of displays whose wallpaper the user has to choose again.
    @Published var byHand: [String] = []

    /// There is something in `byHand` to tell the user.
    var onByHand: (() -> Void)?

    private let game: GameController
    private let development: DevelopmentRun
    /// Where the pictures go. Nil writes none: a development run keeps out of the usual folder.
    private let folder: URL?
    private let ourFolders: [URL]
    private let files: FileProbe
    private let readDisplays: (() -> [DisplayWallpaper])?
    private var screens: [Screen] = []
    private var policy = SnapshotPolicy()
    /// In memory only, and for the next attempt only.
    private var agreed: [String: URL] = [:]
    private var tries: [String: Int] = [:]
    private var seen: Set<String> = []
    private var lastFile: [String: String] = [:]
    /// Why a new picture is needed.
    private var waiting: String?
    /// Wallpapers are being changed, or were changed so recently that macOS may not tell the truth about them.
    private var working = false
    private var timer: Timer?
    #if DEBUG
    fileprivate var pretends = false
    #endif
    private var checked: (settings: AppSettings, screens: [String: ScreenContent])?

    /// `standInFolder` is where a development run may write its pictures.
    init(game: GameController, development: DevelopmentRun, usualFolder: URL, standInFolder: URL?,
         files: FileProbe? = nil, readDisplays: (() -> [DisplayWallpaper])? = nil) {
        self.game = game
        self.development = development
        self.files = files ?? FileProbe()
        self.readDisplays = readDisplays
        folder = standInFolder ?? (development.dataDirectoryOverridden || development.demo ? nil : usualFolder)
        ourFolders = [usualFolder, standInFolder].compactMap { $0 }
        self.files.onRecovery = { [weak self] in self?.heardRecovery() }
    }

    func start() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.check()
                self?.refreshPending()
            }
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
        if restoreIsDue { work() }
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
        guard working || !filesAreKnown || !targets().isEmpty else {
            agreed = [:]   // an attempt, if not a successful one
            if game.settings.wallpaperMatches { check() }
            return
        }
        if policy.shouldRefresh(reason, now: Date()) { refreshSoon("\(reason)") }
    }

    /// A missing file or a drive that did not answer is back. What it prevented may be possible now.
    private func heardRecovery() {
        check()
        if restoreIsDue { work() }
        note(.skyPhaseChanged)
    }

    private func refreshPending() {
        guard !targets().isEmpty, policy.duePending(now: Date()) else { return }
        refreshSoon("had to wait")
    }

    /// Screens whose wallpaper is to be matched (or, in development, talked about).
    private func targets(_ yes: [String: URL]? = nil) -> [Screen] {
        let rules = rules(yes)
        return screens.filter { screen in
            guard screen.view != nil else { return false }
            if case .leaveAlone = rules.mayMatch(screen.key) { return false }
            return true
        }
    }

    private func refreshSoon(_ reason: String) {
        waiting = waiting ?? reason
        work()
    }

    /// One thing at a time; what comes up meanwhile is done afterwards.
    private func work() {
        guard !working else { return }
        working = true
        Task {
            while true {
                await lookAtFiles()
                let yes = agreed
                agreed = [:]
                if restoreStep(yes) != nil {
                    await restore(yes)
                } else if let reason = waiting {
                    waiting = nil
                    await refresh(reason, yes)
                } else {
                    break
                }
            }
            working = false
            check()
        }
    }

    private func refresh(_ reason: String, _ yes: [String: URL]) async {
        for key in targets(yes).map(\.key) {
            guard let target = targets(yes).first(where: { $0.key == key }),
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
            await change(key, to: file, detail) { self.rules(yes).mayMatch(key) }
        }
    }

    // MARK: What the user is told

    /// Looks again at what the displays have for a wallpaper: the user can change it at any time.
    func check() {
        tell()
        Task {
            await lookAtFiles()
            tell()
        }
    }

    private func tell() {
        #if DEBUG
        if pretends { return }
        #endif
        remember()
        let rules = rules()
        let reached = rules.reachedDisplays
        if !reached.isEmpty { game.settings.unreachedDisplays.removeAll { reached.contains($0) } }

        let byHand = named(rules.byHand)
        if byHand != notRestorable { notRestorable = byHand }
        if rules.canRestore != canRestore { canRestore = rules.canRestore }

        // For the time being, nobody knows.
        let stoppers = working ? [] : game.settings.wallpaperMatches ? rules.matchStoppers : rules.restoreStoppers
        let unknown = rules.displays.filter { $0.url == nil }.map(\.key)
        let stopped = named(stoppers.filter { !unknown.contains($0) }), mute = named(stoppers.filter(unknown.contains))
        if stopped != stoppedBy || mute != unreadable {
            stoppedBy = stopped
            unreadable = mute
            for display in stopped + mute { Self.log.notice("\(display.key, privacy: .public): stands in the way of a change") }
        }
    }

    /// What the connected displays show, for when they are unplugged. Does not look at any files.
    private func remember() {
        guard !working, !screens.isEmpty else { return }
        let names = Dictionary(NSScreen.connected().map { ($0.key, $0.name) }, uniquingKeysWith: { a, _ in a })
        let seen = rules().seeing(names: names, looks: looks())
        if seen != game.settings.seenDisplays { game.settings.seenDisplays = seen }
    }

    /// The connected ones first.
    private func named(_ keys: [String]) -> [Named] {
        let connected = NSScreen.connected()
        let others = keys.filter { key in !connected.contains { $0.key == key } }.compactMap { key in
            game.settings.seenDisplays[key].map { Named(key: key, name: L10n.t(.wallpaperUnplugged, $0.name)) }
        }
        return connected.filter { keys.contains($0.key) }.map { Named(key: $0.key, name: $0.name) } + others
    }

    // MARK: Consent

    /// Whether switching on would need the user's agreement first.
    var needsConsent: Bool { !rules([:]).matchStoppers.isEmpty }

    /// The user wants the village, whatever it costs the displays of the moment. False when the warning was out of
    /// date: then the right one shows now, and the question stands.
    func match() async -> Bool {
        guard await agree() else { return false }
        if game.settings.wallpaperMatches {
            note(.settingsChanged)
        } else {
            game.settings.answerWallpaper(sync: true)   // which leads to a new picture
        }
        return true
    }

    /// The same for a restore that was stopped; unless it has been called off since.
    func goOnRestoring() async -> Bool {
        guard !game.settings.wallpaperSync else { return true }
        guard await agree() else { return false }
        work()
        return true
    }

    private func agree() async -> Bool {
        let warned = notRestorable
        await lookAtFiles()
        tell()
        guard !Task.isCancelled else { return false }
        guard notRestorable.allSatisfy(warned.contains) else { return false }
        agreed = rules().agreement
        return true
    }

    // MARK: Restoring

    /// Stops matching, puts back what can be put back, and tells in `byHand` what cannot.
    func restoreOriginals() {
        tries = [:]
        game.settings = rules().startingRestore
        work()
        check()
    }

    /// The connected displays stay as they are.
    func cancelRestore() {
        let connected = rules().displays.map(\.key)
        game.settings.pendingWallpaperRestores.removeAll { connected.contains($0) }
        check()
    }

    private var restoreIsDue: Bool {
        !game.settings.pendingWallpaperRestores.isEmpty && (!filesAreKnown || restoreStep(agreed) != nil)
    }

    /// Nil when there is nothing to do, or not now.
    private func restoreStep(_ yes: [String: URL]) -> RestoreStep? {
        var rules = rules(yes)
        let step = rules.nextRestore()
        switch step {
        case .putBack, .finished: return step
        case .stopped, .nothing: return nil
        }
    }

    private func restore(_ yes: [String: URL]) async {
        while true {
            await lookAtFiles()
            var rules = rules(yes)
            let step = rules.nextRestore()
            tries = rules.tries
            switch step {
            case .putBack(let key, let url):
                await change(key, to: url, look: game.settings.originalWallpaperLooks[key], "restore") { self.rules(yes).mayRestore(key) }
            case .finished:
                let end = rules.finishingRestore()
                tries = [:]
                game.settings = end.settings
                Self.log.notice("restored, \(end.byHand.count) left to the user")
                let names = named(end.byHand).map(\.name)
                if !names.isEmpty {
                    byHand = names
                    onByHand?()
                }
                return
            case .stopped:
                return
            case .nothing:
                tries = [:]
                return
            }
        }
    }

    static func openWallpaperSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
    }

    // MARK: The wallpaper itself

    /// What to go by at the moment. Asks macOS for the displays, as one may have been plugged in just now.
    private func rules(_ yes: [String: URL]? = nil) -> WallpaperRules {
        let keys = NSScreen.displayKeys(for: NSScreen.screens)
        let shown = Set(screens.filter { $0.content != .off }.map(\.key))
        let displays = readDisplays?() ?? NSScreen.screens.map { screen in
            let key = keys[screen.displayID] ?? "display-\(screen.displayID)"
            return DisplayWallpaper(key: key, url: current(screen), isShown: shown.contains(key))
        }
        return WallpaperRules(displays: displays, settings: game.settings, development: development, agreed: yes ?? agreed,
                              tries: tries, ourFolders: ourFolders, fileExists: files.exists, fileIsPending: files.isPending)
    }

    /// Brings what `rules` knows about the user's pictures up to date, if they can be looked at in reasonable time.
    private func lookAtFiles() async { await files.refresh(rules().files) }

    /// Whether they have been looked at. Until then they count as missing.
    private var filesAreKnown: Bool { files.knows(rules().files) }

    private func current(_ screen: NSScreen) -> URL? {
        NSWorkspace.shared.desktopImageURL(for: screen)
    }

    /// The only place that changes a wallpaper of this Mac, which may change them all. Returns once macOS can be
    /// believed again. `decide` is asked before the wallpapers are written down, and again right before the change.
    /// Without a `look`, the picture fills the screen.
    private func change(_ key: String, to url: URL?, look: WallpaperLook? = nil, _ detail: String,
                        decide: () -> WallpaperDecision) async {
        var recorded = false
        await lookAtFiles()
        if decide().obstacle == nil {
            let new = rules().recording(looks())
            if new != game.settings { game.settings = new }
            recorded = await game.settingsSaved()
        }
        let decision = decide(), before = rules()
        guard case .change = decision else {
            Self.log.notice("\(key, privacy: .public): \(detail, privacy: .public), \(String(describing: decision), privacy: .public)")
            return
        }
        guard let url, let screen = screens.first(where: { $0.key == key })?.screen else { return }
        guard recorded, before.toRecord.isEmpty else {
            Self.log.error("\(key, privacy: .public): left alone, not all wallpapers are on record")
            return
        }
        do {
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: Self.options(look))
            Self.log.notice("\(key, privacy: .public): changed, \(detail, privacy: .public)")
        } catch {
            let e = error as NSError
            Self.log.error("\(key, privacy: .public): not changed (\(e.domain, privacy: .public) \(e.code))")
            return
        }
        // Right after a change, macOS still says what was there before.
        try? await Task.sleep(for: .seconds(5))
        var after = rules()
        after.learn(from: before.displays, changing: key, to: url)
        tries = after.tries
        if after.settings != game.settings { game.settings = after.settings }
    }

    /// How the wallpapers of the displays are shown, where macOS says.
    private func looks() -> [String: WallpaperLook] {
        let keys = NSScreen.displayKeys(for: NSScreen.screens)
        var looks: [String: WallpaperLook] = [:]
        for screen in NSScreen.screens {
            guard let key = keys[screen.displayID], let options = NSWorkspace.shared.desktopImageOptions(for: screen),
                  !options.isEmpty else { continue }
            let fill = (options[.fillColor] as? NSColor)?.usingColorSpace(.sRGB)
            looks[key] = WallpaperLook(
                scaling: (options[.imageScaling] as? NSNumber)?.uintValue,
                clips: (options[.allowClipping] as? NSNumber)?.boolValue,
                fill: fill.map { [$0.redComponent, $0.greenComponent, $0.blueComponent, $0.alphaComponent].map { Double($0) } })
        }
        return looks
    }

    private static func options(_ look: WallpaperLook?) -> [NSWorkspace.DesktopImageOptionKey: Any] {
        guard let look else {
            // Ours is exactly as big as the screen, and with the user's own macOS does the same by itself.
            return [.imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true]
        }
        var options: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
        options[.imageScaling] = look.scaling
        options[.allowClipping] = look.clips
        if let fill = look.fill, fill.count == 4 {
            options[.fillColor] = NSColor(srgbRed: fill[0], green: fill[1], blue: fill[2], alpha: fill[3])
        }
        return options
    }

    // MARK: Files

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
    func pretend(notRestorable: [Named] = [], stoppedBy: [Named] = [], unreadable: [Named] = [], canRestore: Bool = false) {
        pretends = true
        self.notRestorable = notRestorable
        self.stoppedBy = stoppedBy
        self.unreadable = unreadable
        self.canRestore = canRestore
    }
}
#endif
