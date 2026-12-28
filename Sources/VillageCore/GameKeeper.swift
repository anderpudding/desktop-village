import Foundation

/// Runs the research and saves, on a queue of its own so that a huge batch never holds up the animation.
public final class GameKeeper: @unchecked Sendable {
    public struct Outcome: Sendable {
        /// The village the files went to, or the active one before studies were completed.
        public var village: UUID
        public var state: GameState
        public var events: [GameEvent]
    }

    private let store: SaveStore?
    private let onSaveError: @Sendable (Error) -> Void
    private let queue = DispatchQueue(label: "dev.desktopvillage.keeper", qos: .userInitiated)

    // Only touched on `queue`.
    private var game: Game
    private var settings: AppSettings
    private var gameUnsaved = false
    private var settingsUnsaved = false
    private var rng = SystemRandomNumberGenerator()

    /// Without a store nothing is ever saved. A save that fails is tried again with the next change;
    /// `onSaveError` is called on an arbitrary thread.
    public init(store: SaveStore?, state: GameState, settings: AppSettings, fixedDuration: TimeInterval? = nil,
                onSaveError: @escaping @Sendable (Error) -> Void) {
        self.store = store
        self.settings = settings
        self.onSaveError = onSaveError
        game = Game(state: state, fixedDuration: fixedDuration)
    }

    /// `then` is called on an arbitrary thread, after saving.
    public func apply(_ batch: DeletionBatch, now: Date, calendar: Calendar,
                      then: @escaping @Sendable (Outcome) -> Void) {
        queue.async { then(self.score(batch, now, calendar)) }
    }

    /// `then` is called on an arbitrary thread, after saving.
    public func completeStudies(now: Date, then: @escaping @Sendable (Outcome) -> Void) {
        queue.async { then(self.change { $0.completeStudies(now: now) }) }
    }

    public func save(_ new: AppSettings) {
        queue.async {
            self.settings = new
            self.settingsUnsaved = true
            self.saveChanges()
        }
    }

    /// Tells, on an arbitrary thread, whether the settings passed to `save` so far are on disk.
    public func confirmSettingsSaved(then: @escaping @Sendable (Bool) -> Void) {
        queue.async {
            if self.settingsUnsaved { self.saveChanges() }
            then(self.store != nil && !self.settingsUnsaved)
        }
    }

    /// Completes what ended while the app was off, and lets a waiting expedition leave.
    public func startup(now: Date, available: [RegionID]) -> Outcome {
        queue.sync {
            change { $0.completeStudies(now: now) + $0.checkExpedition(available: available) }
        }
    }

    /// Begins the studies for everything still pending, and saves, before it returns. For quitting.
    @discardableResult
    public func finish(_ batch: DeletionBatch?, now: Date, calendar: Calendar) -> GameState {
        queue.sync {
            if let batch { _ = score(batch, now, calendar) } else { saveChanges() }
            return game.state
        }
    }

    func waitUntilIdle() {
        queue.sync {}
    }

    private func score(_ batch: DeletionBatch, _ now: Date, _ calendar: Calendar) -> Outcome {
        let events = game.apply(batch, now: now, calendar: calendar, rng: &rng)
        gameUnsaved = true
        saveChanges()
        // Studies that end first can found a new village, and then the files go there.
        return Outcome(village: game.state.activeVillageID, state: game.state, events: events)
    }

    /// Saves only if something has changed.
    private func change(_ body: (inout Game) -> [GameEvent]) -> Outcome {
        let before = game.state
        let events = body(&game)
        if game.state != before {
            gameUnsaved = true
            saveChanges()
        }
        return Outcome(village: before.activeVillageID, state: game.state, events: events)
    }

    private func saveChanges() {
        guard let store else { return }
        if gameUnsaved {
            do {
                try store.saveGame(game.state)
                gameUnsaved = false
            } catch { onSaveError(error) }
        }
        if settingsUnsaved {
            do {
                try store.saveSettings(settings)
                settingsUnsaved = false
            } catch { onSaveError(error) }
        }
    }
}
