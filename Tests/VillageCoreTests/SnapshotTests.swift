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

    #if !DV_RELEASE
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
    #endif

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
        #expect(can("/Library/Desktop Pictures/Solid Colors/Teal.png"))
        #expect(can("/System/LibraryOfMine/a.jpg"))
    }

    /// macOS changes them, so a picture shown now is not what the user has chosen.
    @Test func shuffledFoldersAndWhatBelongsToMacOSCannotBeRestored() {
        func can(_ path: String, isFolder: Bool = false) -> Bool {
            WallpaperRestorability.isRestorable(URL(fileURLWithPath: path, isDirectory: isFolder))
        }
        #expect(!can("/Users/x/Pictures/Holiday", isFolder: true))
        #expect(!can("/System/Library/Desktop Pictures/Solid Colors/Teal.png"))
        #expect(!can("/system/library/Desktop Pictures/Hills.heic"))
        #expect(!can("/System/Library/AssetsV2/x/a.heic"))
    }

    @Test func aPictureThatIsGoneCannotBeRestored() {
        #expect(WallpaperRestorability.isRestorable(picture) { _ in true })
        #expect(!WallpaperRestorability.isRestorable(picture) { _ in false })
        #expect(!WallpaperRestorability.isRestorable(nil) { _ in true })
    }

    private var moving: URL { URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic") }
    private var mine: URL { ours.appendingPathComponent("ABC-a.png") }
    private var gone: URL { URL(fileURLWithPath: "/Users/x/gone.jpg") }
    private func exists(_ url: URL) -> Bool { url != gone }

    private func kind(_ url: URL?) -> CurrentWallpaper { CurrentWallpaper(url, ourFolders: [ours], fileExists: exists) }

    @Test func whatIsOnScreenNow() {
        #expect(kind(nil) == .unknown)
        #expect(kind(mine) == .ours)
        #expect(kind(picture) == .restorable)
        #expect(kind(gone) == .unrestorable)
        #expect(kind(moving) == .unrestorable)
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
        func asks(_ s: AppSettings) -> Bool { s.asksAboutWallpaper(canReadTrash: true) }
        var s = AppSettings()
        #expect(!asks(s))          // the guide comes first
        s.onboardingShown = true
        #expect(asks(s))
        s.wallpaperSync = false    // already said no
        #expect(!asks(s))
        s.answerWallpaper(sync: true)
        #expect(!asks(s))
    }

    @Test func theQuestionWaitsUntilTheTrashCanBeRead() {
        var s = AppSettings()
        s.onboardingShown = true
        #expect(!s.asksAboutWallpaper(canReadTrash: false))
        #expect(s.asksAboutWallpaper(canReadTrash: true))
    }

    @Test func closingTheQuestionMeansNotNow() {
        var s = AppSettings()
        s.onboardingShown = true
        s.dismissWallpaperQuestion()
        #expect(s.wallpaperAnswered && !s.wallpaperSync && !s.wallpaperMatches)
        #expect(!s.asksAboutWallpaper(canReadTrash: true))
        // Asked again about a display that stands in the way, after a yes: that still holds.
        s.answerWallpaper(sync: true)
        s.dismissWallpaperQuestion()
        #expect(s.wallpaperMatches)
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

    // MARK: Clicks

    /// The first click may only be meant to bring the window forward, and one that comes right after it
    /// may be meant for what was there before.
    @Test func clicksCountAfterAMoment() {
        var clicks = ClickGuard(delay: 1)
        #expect(!clicks.allows(at: 100))
        clicks.begin(at: 100)
        #expect(!clicks.allows(at: 100))
        #expect(!clicks.allows(at: 100.9))
        #expect(clicks.allows(at: 101))
        clicks.begin(at: 200)
        #expect(!clicks.allows(at: 200.5))
        #expect(clicks.allows(at: 201.5))
        clicks.end()
        #expect(!clicks.allows(at: 300))
    }
}
