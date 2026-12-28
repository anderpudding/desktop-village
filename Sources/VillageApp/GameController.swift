import AppKit
import Combine
import os
import VillageCore

/// The game as it runs: watches the trash, has what is thrown away studied, and owns the state and the settings.
@MainActor
final class GameController: ObservableObject {
    nonisolated private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "game")
    private static let flushInterval: TimeInterval = 0.5
    private static let accessInterval: TimeInterval = 5

    @Published private(set) var state: GameState
    /// False is observer mode: without permission the village lives on but does not grow.
    /// Pausing does not change this.
    @Published private(set) var watching = false
    /// A change takes effect at once and is saved.
    @Published var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            keeper.save(settings)
            if settings.paused != oldValue.paused { updateWatcher() }
            onChange?()
            if settings.needsNewWallpaper(since: oldValue) { onNewPicture?(.settingsChanged) }
        }
    }

    /// The state or the settings have changed: the screens may have to show something else.
    var onChange: (() -> Void)?
    /// The village looks different from now on.
    var onNewPicture: ((SnapshotReason) -> Void)?
    /// Files thrown away, for the screens that show this village.
    var onDeletions: ((_ village: UUID, _ categories: [Category]) -> Void)?

    private let keeper: GameKeeper
    private lazy var watcher = TrashWatcher { [weak self] in self?.handle($0) }
    private var intake = DeletionIntake()
    private var flushTimer: Timer?
    private var accessTimer: Timer?

    /// Without a store nothing is ever saved.
    init(store: SaveStore?, state: GameState, settings: AppSettings, fixedDuration: TimeInterval? = nil) {
        self.state = state
        self.settings = settings
        keeper = GameKeeper(store: store, state: state, settings: settings, fixedDuration: fixedDuration) { error in
            // Domain and code only: a description can contain a path.
            let e = error as NSError
            Self.log.error("save failed (\(e.domain, privacy: .public) \(e.code)), trying again with the next change")
        }
    }

    func startup() {
        // Not when the save is read: relics found meanwhile have to count as new. A new region arrives with an app update.
        show(keeper.startup(now: Date(), available: RegionCatalog.shipped))

        watcher.onLost = { [weak self] in self?.setWatching(false) }
        if !checkAccess() { Self.log.notice("observer mode: no access to the trash") }
        let timer = Timer(timeInterval: Self.accessInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.checkAccess()
                self?.completeDueStudies()
            }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        accessTimer = timer
    }

    /// Begins studies for what is still pending, and saves. Call once, when quitting.
    func shutdown() {
        accessTimer?.invalidate()
        flushTimer?.invalidate()
        watcher.stop()
        keeper.finish(intake.flush(now: .distantFuture), now: Date(), calendar: .current)
    }

    /// The villagers come for the files right away; scoring waits until the whole cleanup has arrived.
    func handle(_ items: [DeletedItem]) {
        let new = intake.take(items, at: Date(), paused: settings.paused)
        Self.log.notice("\(items.count) file(s) thrown away, \(new.count) new")
        guard !new.isEmpty else { return }
        onDeletions?(state.activeVillageID, new)
        if flushTimer == nil { startFlushTimer() }
    }

    /// Whether the settings as they are now are on disk.
    func settingsSaved() async -> Bool {
        await withCheckedContinuation { c in keeper.confirmSettingsSaved { c.resume(returning: $0) } }
    }

    // MARK: Access

    /// Also runs every few seconds by itself.
    @discardableResult
    func checkAccess() -> Bool {
        setWatching(TrashAccess.hasFullDiskAccess())
        return watching
    }

    private func setWatching(_ new: Bool) {
        if watching != new {
            watching = new
            Self.log.notice("\(new ? "watching the trash" : "observer mode: lost access to the trash", privacy: .public)")
        }
        updateWatcher()
    }

    /// A paused watcher is stopped outright, so whatever is thrown away meanwhile is never counted.
    private func updateWatcher() {
        if watching, !settings.paused { watcher.start() } else { watcher.stop() }
    }

    // MARK: Scoring

    /// Runs only while something is waiting to be scored.
    private func startFlushTimer() {
        let timer = Timer(timeInterval: Self.flushInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        flushTimer = timer
    }

    private func flush() {
        guard let batch = intake.flush(now: Date()) else { return }
        flushTimer?.invalidate()
        flushTimer = nil
        keeper.apply(batch, now: Date(), calendar: .current) { [weak self] outcome in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.show(outcome) } }
        }
    }

    /// Research goes on while paused and without access to the trash.
    private func completeDueStudies() {
        let now = Date()
        guard state.hasDueStudy(now: now) else { return }
        keeper.completeStudies(now: now) { [weak self] outcome in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.show(outcome) } }
        }
    }

    private func show(_ outcome: GameKeeper.Outcome) {
        guard outcome.state != state else { return }
        state = outcome.state
        let village = state.villages.first { $0.id == outcome.village }
        Self.log.notice("village level \(village?.level ?? 0), \(village?.totalPoints ?? 0) points, \(outcome.events.count) events")
        onChange?()
        if let reason = SnapshotReason(outcome.events) { onNewPicture?(reason) }
    }
}

#if DEBUG
extension GameController {
    /// For looking at the windows; the trash is not watched.
    func pretend(watching: Bool) { self.watching = watching }
}
#endif
