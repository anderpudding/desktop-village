import Testing
import Foundation
@testable import VillageCore

private let noon = Date(timeIntervalSince1970: 1_800_000_000)
private var utc: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}

private func batch(_ n: Int, _ category: VillageCore.Category = .tech) -> DeletionBatch {
    let item = DeletedItem(category: category, ext: "xyz", sizeBytes: 10, isDirectory: false, createdAt: nil, modifiedAt: nil,
                           nameFlags: NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false),
                           identity: 1)
    return DeletionBatch(items: Array(repeating: item, count: n), startedAt: noon)
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    var value: Int { lock.withLock { n } }
    func add() { lock.withLock { n += 1 } }
}

@Suite struct GameKeeperTests {
    /// Not created yet.
    private let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    private var store: SaveStore { SaveStore(directory: dir) }

    private func keeper(_ state: GameState = .fresh(), saves: Bool = true, errors: Counter = Counter()) -> GameKeeper {
        GameKeeper(store: saves ? store : nil, state: state, settings: AppSettings()) { _ in errors.add() }
    }

    private func apply(_ batch: DeletionBatch, to keeper: GameKeeper) async -> GameKeeper.Outcome {
        await withCheckedContinuation { c in keeper.apply(batch, now: noon, calendar: utc) { c.resume(returning: $0) } }
    }

    private func complete(_ keeper: GameKeeper) async -> GameKeeper.Outcome {
        await withCheckedContinuation { c in
            keeper.completeStudies(now: noon.addingTimeInterval(7200)) { c.resume(returning: $0) }
        }
    }

    private func clean() { try? FileManager.default.removeItem(at: dir) }

    @Test func applyScoresAndSaves() async {
        defer { clean() }
        let start = GameState.fresh()
        let k = keeper(start)
        _ = await apply(batch(3), to: k)
        let out = await complete(k)
        #expect(out.village == start.activeVillageID)
        #expect(out.state.villages[0].points[.tech] == 3)
        #expect(out.events.contains(.researched(village: start.activeVillageID, category: .tech, amount: 3)))
        #expect(store.loadGame() == out.state)
        _ = await apply(batch(2), to: k)
        let more = await complete(k)
        #expect(more.state.villages[0].points[.tech] == 5)
        #expect(store.loadGame() == more.state)
    }

    @Test func failedSaveIsReportedAndRetriedOnTheNextChange() async throws {
        defer { clean() }
        try Data().write(to: dir)   // a file where the folder should be
        let errors = Counter()
        let k = keeper(errors: errors)
        let out = await apply(batch(3), to: k)
        #expect(errors.value == 1)
        try FileManager.default.removeItem(at: dir)
        k.save(AppSettings())   // any change will do
        _ = k.finish(nil, now: noon, calendar: utc)
        #expect(errors.value == 1)
        #expect(store.loadGame() == out.state)
        #expect(await complete(k).state.villages[0].points[.tech] == 3)
    }

    @Test func settingsAreSavedAndRetried() throws {
        defer { clean() }
        try Data().write(to: dir)
        let errors = Counter()
        let k = keeper(errors: errors)
        var s = AppSettings()
        s.skyMode = .fixed(.night)
        k.save(s)
        k.waitUntilIdle()
        #expect(errors.value == 1)
        try FileManager.default.removeItem(at: dir)
        _ = k.finish(batch(1), now: noon, calendar: utc)
        #expect(store.loadSettings() == s)
        #expect(store.loadGame().villages[0].studies[.tech]?.fileCount == 1)
    }

    /// The wallpaper may only change once the original is known to be on disk.
    @Test func saysWhetherTheSettingsAreOnDisk() async throws {
        defer { clean() }
        func saved(_ k: GameKeeper) async -> Bool {
            await withCheckedContinuation { c in k.confirmSettingsSaved { c.resume(returning: $0) } }
        }
        try Data().write(to: dir)
        let k = keeper()
        #expect(await saved(k))   // nothing has changed since they were read
        var s = AppSettings()
        s.originalWallpapers["A"] = URL(fileURLWithPath: "/Users/x/a.jpg")
        k.save(s)
        #expect(await !saved(k))
        try FileManager.default.removeItem(at: dir)
        #expect(await saved(k))   // tried again
        #expect(store.loadSettings() == s)
        #expect(await !saved(keeper(saves: false)))
    }

    @Test func finishBeginsStudiesForTheLastBatchBeforeReturning() {
        defer { clean() }
        let k = keeper()
        k.apply(batch(2), now: noon, calendar: utc) { _ in }
        let state = k.finish(batch(1), now: noon, calendar: utc)
        #expect(state.villages[0].studies[.tech]?.fileCount == 3)
        #expect(store.loadGame() == state)
    }

    @Test func withoutAStoreNothingIsWritten() async {
        defer { clean() }
        let k = keeper(saves: false)
        _ = await apply(batch(3), to: k)
        k.save(AppSettings())
        _ = k.finish(batch(1), now: noon, calendar: utc)
        #expect(!FileManager.default.fileExists(atPath: dir.path))
    }

    @Test func nothingToSaveWritesNothing() {
        defer { clean() }
        _ = keeper().finish(nil, now: noon, calendar: utc)
        #expect(!FileManager.default.fileExists(atPath: dir.path))
    }

    /// A new region arrives with an app update, so a waiting expedition leaves when the app starts.
    @Test func expeditionLeavesAtStartup() {
        defer { clean() }
        var grown = GameState.fresh()
        grown.villages[0].points = [.art: 2000]
        grown.expeditionWaiting = true
        let k = keeper(grown)
        let out = k.startup(now: noon, available: [.meadow, .snowpeak])
        #expect(out.state.villages.count == 2)
        #expect(out.state.activeVillageID == out.state.villages[1].id)
        #expect(out.events.contains(.villageFounded(village: out.state.activeVillageID, region: .snowpeak)))
        #expect(store.loadGame() == out.state)
    }

    /// The app may be killed, so nothing may wait for quitting.
    @Test func aStudyIsOnDiskAsSoonAsItBegins() async {
        defer { clean() }
        _ = await apply(batch(3), to: keeper())
        #expect(store.loadGame().villages[0].studies[.tech]?.fileCount == 3)
    }

    @Test func startupFinishesWhatEndedWhileTheAppWasOff() async {
        defer { clean() }
        _ = await apply(batch(3), to: keeper())
        let out = keeper(store.loadGame()).startup(now: noon.addingTimeInterval(86_400), available: [.meadow])
        #expect(out.state.villages[0].points[.tech] == 3)
        #expect(store.loadGame() == out.state)
    }
}
