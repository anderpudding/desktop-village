import Foundation

/// Scores deletions and saves, on a queue of its own so that a huge batch never holds up the animation.
public final class GameKeeper: @unchecked Sendable {
    public struct Outcome: Sendable {
        /// The village the files went to; the active one may be another by now.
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
    public init(store: SaveStore?, state: GameState, settings: AppSettings,
                onSaveError: @escaping @Sendable (Error) -> Void) {
        self.store = store
        self.settings = settings
        self.onSaveError = onSaveError
        game = Game(state: state)
    }

    /// `then` is called on an arbitrary thread, after saving.
    public func apply(_ batch: DeletionBatch, calendar: Calendar, then: @escaping @Sendable (Outcome) -> Void) {
        queue.async { then(self.score(batch, calendar)) }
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

    public func checkExpedition(available: [RegionID]) -> Outcome {
        queue.sync {
            let village = game.state.activeVillageID
            let before = game.state
            let events = game.checkExpedition(available: available)
            if game.state != before {
                gameUnsaved = true
                saveChanges()
            }
            return Outcome(village: village, state: game.state, events: events)
        }
    }

    /// Scores and saves everything still pending before it returns. For quitting.
    @discardableResult
    public func finish(_ batch: DeletionBatch?, calendar: Calendar) -> GameState {
        queue.sync {
            if let batch { _ = score(batch, calendar) } else { saveChanges() }
            return game.state
        }
    }

    func waitUntilIdle() {
        queue.sync {}
    }

    private func score(_ batch: DeletionBatch, _ calendar: Calendar) -> Outcome {
        let village = game.state.activeVillageID
        let events = game.apply(batch, calendar: calendar, rng: &rng)
        gameUnsaved = true
        saveChanges()
        return Outcome(village: village, state: game.state, events: events)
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
