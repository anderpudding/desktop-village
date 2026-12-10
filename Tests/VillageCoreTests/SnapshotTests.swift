import Foundation
import Testing
@testable import VillageCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

/// A mutating call cannot stand inside #expect.
private final class Policy {
    private var policy = SnapshotPolicy()
    func shouldRefresh(_ r: SnapshotReason, now: Date) -> Bool { policy.shouldRefresh(r, now: now) }
    func duePending(now: Date) -> Bool { policy.duePending(now: now) }
}

@Suite struct SnapshotTests {
    // MARK: How often

    @Test func fourRefreshesAnHour() {
        let policy = Policy()
        let results = (0..<5).map { policy.shouldRefresh(.villageLevelUp, now: at(Double($0) * 61)) }
        #expect(results == [true, true, true, true, false])
        #expect(!policy.duePending(now: at(3599)))
        #expect(policy.duePending(now: at(3600)))   // the first one is an hour old now
        #expect(!policy.duePending(now: at(3600)))
    }

    @Test func aRefusedRefreshComesLater() {
        let policy = Policy()
        #expect(policy.shouldRefresh(.buildingLevelUp, now: at(0)))
        #expect(!policy.shouldRefresh(.relicPlaced, now: at(30)))
        #expect(!policy.duePending(now: at(30)))
        #expect(!policy.duePending(now: at(59)))
        #expect(policy.duePending(now: at(61)))
        #expect(!policy.duePending(now: at(200)))
    }

    @Test func nothingIsDueWithoutARefusal() {
        let policy = Policy()
        #expect(!policy.duePending(now: at(0)))
        #expect(policy.shouldRefresh(.skyPhaseChanged, now: at(0)))
        #expect(!policy.duePending(now: at(120)))
    }

    @Test(arguments: [SnapshotReason.launch, .settingsChanged])
    func launchAndSettingsAlwaysRefresh(reason: SnapshotReason) {
        let policy = Policy()
        for n in 0..<10 { #expect(policy.shouldRefresh(reason, now: at(Double(n)))) }
        // They are refreshes like any other to those that have to wait.
        #expect(!policy.shouldRefresh(.villageLevelUp, now: at(100)))
    }

    @Test func aRefreshShowsWhatWasPendingToo() {
        let policy = Policy()
        #expect(policy.shouldRefresh(.villageLevelUp, now: at(0)))
        #expect(!policy.shouldRefresh(.villageLevelUp, now: at(10)))
        #expect(policy.shouldRefresh(.settingsChanged, now: at(20)))
        #expect(!policy.duePending(now: at(500)))
    }

    @Test func aClockSetBackDoesNotBlockRefreshes() {
        let policy = Policy()
        #expect(policy.shouldRefresh(.villageLevelUp, now: at(100_000)))
        #expect(policy.shouldRefresh(.villageLevelUp, now: at(0)))
    }

    @Test func eventsThatChangeThePicture() {
        let v = UUID()
        func reason(_ events: GameEvent...) -> SnapshotReason? { SnapshotReason(events) }
        #expect(reason() == nil)
        #expect(reason(.researched(village: v, category: .art, amount: 1), .expeditionWaiting) == nil)
        #expect(reason(.researched(village: v, category: .art, amount: 1),
                       .buildingLevelUp(village: v, category: .art, level: 2)) == .buildingLevelUp)
        #expect(reason(.villageLevelUp(village: v, level: 2)) == .villageLevelUp)
        #expect(reason(.relicFound(id: "empty_box", village: v)) == .relicPlaced)
        #expect(reason(.villageFounded(village: v, region: .snowpeak)) == .villageLevelUp)
    }

    // MARK: May the wallpaper be touched?

    private func decide(_ purpose: WallpaperDecision.Purpose = .match, answered: Bool = true, sync: Bool = true,
                        dataDir: Bool = false, demo: Bool = false,
                        content: ScreenContent = .skyOnly) -> WallpaperDecision {
        .decide(purpose, answered: answered, sync: sync, dataDirectoryOverridden: dataDir, demo: demo, content: content)
    }

    @Test func matchingNeedsAnAnswerSyncAndAVisibleScreen() {
        #expect(decide() == .change)
        #expect(decide(content: .village(UUID())) == .change)
        #expect(decide(answered: false) == .leaveAlone(.notAnswered))
        #expect(decide(sync: false) == .leaveAlone(.syncOff))
        #expect(decide(content: .off) == .leaveAlone(.screenOff))
    }

    @Test func restoringNeedsSyncToBeOff() {
        #expect(decide(.restore, sync: false) == .change)
        #expect(decide(.restore, sync: false, content: .off) == .change)
        #expect(decide(.restore, sync: true) == .leaveAlone(.syncOn))
        #expect(decide(.restore, answered: false, sync: false) == .leaveAlone(.notAnswered))
    }

    /// Whatever else is true, development runs never change the wallpaper.
    @Test func developmentRunsNeverChangeTheWallpaper() {
        for purpose in [WallpaperDecision.Purpose.match, .restore] {
            for bits in 0..<8 {
                let content: ScreenContent = bits & 4 == 0 ? .village(UUID()) : .off
                for (dataDir, demo) in [(true, false), (false, true), (true, true)] {
                    let decision = decide(purpose, answered: bits & 1 == 0, sync: bits & 2 == 0,
                                          dataDir: dataDir, demo: demo, content: content)
                    guard case .dryRun = decision else {
                        Issue.record("\(purpose) \(bits) \(dataDir) \(demo): \(decision)")
                        continue
                    }
                }
            }
        }
        #expect(decide(dataDir: true) == .dryRun(nil))
        #expect(decide(answered: false, demo: true) == .dryRun(.notAnswered))
    }

    @Test func developmentIsToldByTheEnvironment() {
        func runs(_ env: [String: String]) -> [Bool] {
            let d = DevelopmentRun(environment: env)
            return [d.dataDirectoryOverridden, d.demo]
        }
        #expect(runs([:]) == [false, false])
        #expect(runs(["HOME": "/Users/x"]) == [false, false])
        #expect(runs(["DV_DATA_DIR": "/tmp/x"]) == [true, false])
        #expect(runs(["DV_DATA_DIR": ""]) == [true, false])
        #expect(runs(["DV_DEMO_LEVEL": "5"]) == [false, true])
        #expect(runs(["DV_DEMO_LEVEL": "five"]) == [false, true])
        #expect(runs(["DV_DEMO_SKY": "night"]) == [false, true])
    }

    // MARK: Originals

    private let ours = URL(fileURLWithPath: "/Users/x/Library/Application Support/DesktopVillage/Wallpapers", isDirectory: true)
    private let picture = URL(fileURLWithPath: "/Users/x/Pictures/a.jpg")

    @Test func restorability() {
        func can(_ path: String) -> Bool { WallpaperRestorability.isRestorable(URL(fileURLWithPath: path)) }
        #expect(!WallpaperRestorability.isRestorable(nil))
        #expect(!can("/System/Library/CoreServices/DefaultDesktop.heic"))
        #expect(!can("/System/Library/Wallpapers/x.heic"))
        #expect(!can("/System/Library/Wallpapers/.default/DefaultAerial.heic"))
        #expect(!can("/System/Library/../Library/Wallpapers/x.heic"))
        #expect(!can("/a.madesktop"))
        #expect(!can("/a.MADESKTOP"))
        #expect(!WallpaperRestorability.isRestorable(URL(string: "https://example.com/a.jpg")))
        #expect(can("/Users/x/Pictures/a.jpg"))
        #expect(can("/System/Library/Desktop Pictures/Solid Colors/Teal.png"))
        #expect(can("/System/Library/WallpapersOfMine/a.jpg"))
    }

    @Test func aPictureThatIsGoneCannotBeRestored() {
        #expect(WallpaperRestorability.isRestorable(picture) { _ in true })
        #expect(!WallpaperRestorability.isRestorable(picture) { _ in false })
        #expect(!WallpaperRestorability.isRestorable(nil) { _ in true })
    }

    private func toRecord(_ current: URL?, recorded: URL? = nil) -> URL? {
        WallpaperOriginals.toRecord(current: current, recorded: recorded, ourFolders: [ours])
    }

    @Test func originalsAreRecordedOnce() {
        #expect(toRecord(picture) == picture)
        #expect(toRecord(picture, recorded: URL(fileURLWithPath: "/Users/x/b.jpg")) == nil)
        #expect(toRecord(nil) == nil)
        let standIn = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")
        #expect(toRecord(standIn) == standIn)   // cannot be restored, but says that the user had something else
    }

    @Test func ourOwnPicturesAreNeverTheOriginal() {
        let mine = ours.appendingPathComponent("ABC-a.png")
        #expect(toRecord(mine) == nil)
        #expect(toRecord(URL(fileURLWithPath: mine.path.lowercased())) == nil)
        #expect(toRecord(URL(fileURLWithPath: ours.path + "/../Wallpapers/ABC-a.png")) == nil)
        #expect(toRecord(URL(fileURLWithPath: ours.path + "2/a.png")) != nil)
        // Even if one slipped in once.
        #expect(toRecord(picture, recorded: mine) == picture)
        #expect(WallpaperOriginals.original(current: mine, recorded: mine, ourFolders: [ours]) == nil)
    }

    @Test func theOriginalIsTheRecordedOneOrElseTheCurrentOne() {
        let old = URL(fileURLWithPath: "/Users/x/old.jpg")
        func original(_ current: URL?, _ recorded: URL?) -> URL? {
            WallpaperOriginals.original(current: current, recorded: recorded, ourFolders: [ours])
        }
        #expect(original(picture, old) == old)
        #expect(original(picture, nil) == picture)
        #expect(original(nil, nil) == nil)
        #expect(original(ours.appendingPathComponent("A-b.png"), nil) == nil)
    }

    // MARK: Restoring

    @Test func restorePlan() {
        let gone = URL(fileURLWithPath: "/Users/x/gone.jpg")
        let moving = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")
        let plan = RestorePlan(
            originals: ["here": picture, "hereMoving": moving, "hereGone": gone,
                        "hereOurs": ours.appendingPathComponent("hereOurs-a.png"), "away": picture, "awayMoving": moving],
            connected: ["here": picture, "hereMoving": picture, "hereGone": picture, "hereOurs": picture,
                        "reset": ours.appendingPathComponent("reset-a.png"),   // ours, but nothing was recorded
                        "untouched": picture],
            ourFolders: [ours], fileExists: { $0 != gone })
        #expect(plan.now == ["here": picture])
        #expect(plan.later == ["away"])
        #expect(plan.byHand == ["awayMoving", "hereGone", "hereMoving", "hereOurs", "reset"])
    }

    @Test func nothingToRestore() {
        let plan = RestorePlan(originals: [:], connected: ["a": picture, "b": nil], ourFolders: [ours], fileExists: { _ in true })
        #expect(plan.now.isEmpty && plan.later.isEmpty && plan.byHand.isEmpty)
    }

    // MARK: Settings

    @Test func answeringTheQuestion() {
        var s = AppSettings()
        s.pendingWallpaperRestores = ["A"]
        s.answerWallpaper(sync: false)
        #expect(s.wallpaperAnswered && !s.wallpaperSync && s.pendingWallpaperRestores == ["A"])
        s.answerWallpaper(sync: true)   // on again: nothing is to be restored any more
        #expect(s.wallpaperAnswered && s.wallpaperSync && s.pendingWallpaperRestores.isEmpty)
    }

    @Test func theQuestionIsAskedOnce() {
        var s = AppSettings()
        #expect(!s.asksAboutWallpaper)   // the guide does
        s.onboardingShown = true
        #expect(s.asksAboutWallpaper)
        s.wallpaperSync = false          // already said no
        #expect(!s.asksAboutWallpaper)
        s.answerWallpaper(sync: true)
        #expect(!s.asksAboutWallpaper)
    }

    @Test func settingsThatChangeThePicture() {
        func changes(answered: Bool = true, _ change: (inout AppSettings) -> Void) -> Bool {
            var old = AppSettings()
            old.wallpaperAnswered = answered
            var new = old
            change(&new)
            return new.needsNewWallpaper(since: old)
        }
        #expect(!changes { _ in })
        #expect(changes { $0.skyMode = .fixed(.night) })
        #expect(changes { $0.dockPlacement = .screenBottom })
        #expect(changes { $0.screens["A"] = .skyOnly })
        #expect(changes(answered: false) { $0.answerWallpaper(sync: true) })
        #expect(!changes(answered: false) { $0.answerWallpaper(sync: false) })
        #expect(!changes { $0.wallpaperSync = false })
        #expect(!changes { $0.paused = true })
        #expect(!changes { $0.originalWallpapers["A"] = URL(fileURLWithPath: "/a.jpg") })
        var off = AppSettings()
        off.answerWallpaper(sync: false)
        var on = off
        on.answerWallpaper(sync: true)
        #expect(on.needsNewWallpaper(since: off))
    }

    // MARK: Files

    @Test func pictureFilesTakeTurns() {
        func next(_ current: String?, last: String? = nil) -> String {
            WallpaperFile.next(key: "K", current: current.map { ours.appendingPathComponent($0) }, last: last)
        }
        #expect(next(nil) == "K-a.png")
        #expect(next("K-a.png") == "K-b.png")
        #expect(next("K-b.png") == "K-a.png")
        #expect(next("other.jpg") == "K-a.png")
        #expect(next(nil, last: "K-a.png") == "K-b.png")
        #expect(next("K-a.png", last: "K-a.png") == "K-b.png")
        #expect(next("K-a.png", last: "K-b.png") == "K-b.png")   // what is on screen must not be overwritten
    }
}
