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
                        dataDir: Bool = false, demo: Bool = false, content: ScreenContent = .skyOnly,
                        current: CurrentWallpaper = .restorable, agreed: Bool = false) -> WallpaperDecision {
        .decide(purpose, answered: answered, sync: sync, dataDirectoryOverridden: dataDir, demo: demo,
                content: content, current: current, agreed: agreed)
    }

    @Test func matchingNeedsAnAnswerSyncAndAVisibleScreen() {
        #expect(decide() == .change)
        #expect(decide(content: .village(UUID())) == .change)
        #expect(decide(answered: false) == .leaveAlone(.notAnswered))
        #expect(decide(sync: false) == .leaveAlone(.syncOff))
        #expect(decide(content: .off) == .leaveAlone(.screenOff))
    }

    /// At launch, when a monitor is plugged in, when another display becomes the main one: no matter why.
    @Test func aWallpaperThatCannotBeRestoredNeedsConsentForThatScreen() {
        #expect(decide(current: .unrestorable) == .leaveAlone(.notAgreed))
        #expect(decide(current: .unrestorable, agreed: true) == .change)
        #expect(decide(current: .ours) == .change)   // replaced before
        #expect(decide(dataDir: true, current: .unrestorable) == .dryRun(.notAgreed))
        // Agreeing does not stand in for the answer or the switch.
        #expect(decide(answered: false, current: .unrestorable, agreed: true) == .leaveAlone(.notAnswered))
        #expect(decide(sync: false, current: .unrestorable, agreed: true) == .leaveAlone(.syncOff))
    }

    @Test func aWallpaperNobodyKnowsIsLeftAlone() {
        #expect(decide(current: .unknown) == .leaveAlone(.unknownWallpaper))
        #expect(decide(current: .unknown, agreed: true) == .leaveAlone(.unknownWallpaper))
        #expect(decide(.restore, sync: false, current: .unknown) == .leaveAlone(.notOurs))
    }

    @Test func restoringNeedsSyncToBeOffAndOurPicture() {
        #expect(decide(.restore, sync: false, current: .ours) == .change)
        #expect(decide(.restore, sync: false, content: .off, current: .ours) == .change)
        #expect(decide(.restore, sync: true, current: .ours) == .leaveAlone(.syncOn))
        #expect(decide(.restore, answered: false, sync: false, current: .ours) == .leaveAlone(.notAnswered))
        #expect(decide(.restore, sync: false, current: .restorable) == .leaveAlone(.notOurs))
        #expect(decide(.restore, sync: false, current: .unrestorable, agreed: true) == .leaveAlone(.notOurs))
    }

    /// Whatever else is true, development runs never change the wallpaper.
    @Test func developmentRunsNeverChangeTheWallpaper() {
        for purpose in [WallpaperDecision.Purpose.match, .restore] {
            for current in [CurrentWallpaper.ours, .restorable, .unrestorable, .unknown] {
                for bits in 0..<16 {
                    let content: ScreenContent = bits & 4 == 0 ? .village(UUID()) : .off
                    for (dataDir, demo) in [(true, false), (false, true), (true, true)] {
                        let decision = decide(purpose, answered: bits & 1 == 0, sync: bits & 2 == 0, dataDir: dataDir,
                                              demo: demo, content: content, current: current, agreed: bits & 8 == 0)
                        guard case .dryRun = decision else {
                            Issue.record("\(purpose) \(current) \(bits) \(dataDir) \(demo): \(decision)")
                            continue
                        }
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

    private var moving: URL { URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic") }
    private var mine: URL { ours.appendingPathComponent("ABC-a.png") }
    private var gone: URL { URL(fileURLWithPath: "/Users/x/gone.jpg") }
    private func exists(_ url: URL) -> Bool { url != gone }

    private func toRecord(_ current: URL?, recorded: URL? = nil) -> URL? {
        WallpaperOriginals.toRecord(current: current, recorded: recorded, ourFolders: [ours])
    }

    @Test func whatIsOnScreenIsRecorded() {
        let old = URL(fileURLWithPath: "/Users/x/old.jpg")
        #expect(toRecord(picture) == picture)
        #expect(toRecord(moving) == moving)   // cannot be restored, but says that the user had something else
        #expect(toRecord(picture, recorded: old) == picture)
        #expect(toRecord(moving, recorded: old) == moving)
        #expect(toRecord(picture, recorded: picture) == nil)
        #expect(toRecord(nil) == nil)
        #expect(toRecord(nil, recorded: old) == nil)
        #expect(toRecord(mine, recorded: old) == nil)   // ours: the record stands
    }

    @Test func ourOwnPicturesAreNeverTheOriginal() {
        #expect(toRecord(mine) == nil)
        #expect(toRecord(URL(fileURLWithPath: mine.path.lowercased())) == nil)
        #expect(toRecord(URL(fileURLWithPath: ours.path + "/../Wallpapers/ABC-a.png")) == nil)
        #expect(toRecord(URL(fileURLWithPath: ours.path + "2/a.png")) != nil)
        // Even if one slipped in once.
        #expect(toRecord(picture, recorded: mine) == picture)
    }

    /// An ordinary picture chosen while sync is on is what comes back.
    @Test func aPictureChosenMeanwhileIsRestored() {
        let new = URL(fileURLWithPath: "/Users/x/new.jpg")
        var originals = ["A": picture]
        #expect(decide(current: kind(new)) == .change)
        originals["A"] = toRecord(new, recorded: originals["A"]) ?? originals["A"]
        #expect(plan(originals, ["A": mine]).now == ["A": new])
    }

    /// The older picture must not come back as if it were the one the user agreed to lose.
    @Test func anAgreedMovingWallpaperReplacesAnOlderRecord() {
        var originals = ["A": picture]
        #expect(decide(current: kind(moving), agreed: true) == .change)
        originals["A"] = toRecord(moving, recorded: originals["A"]) ?? originals["A"]
        let plan = plan(originals, ["A": mine])
        #expect(plan.now.isEmpty && plan.byHand == ["A"])
    }

    private func kind(_ url: URL?) -> CurrentWallpaper { CurrentWallpaper(url, ourFolders: [ours], fileExists: exists) }

    @Test func whatIsOnScreenNow() {
        #expect(kind(nil) == .unknown)
        #expect(kind(mine) == .ours)
        #expect(kind(picture) == .restorable)
        #expect(kind(gone) == .unrestorable)
        #expect(kind(moving) == .unrestorable)
    }

    /// What the warning goes by.
    @Test func restorableGoesByWhatIsOnScreenNow() {
        func can(_ pairs: (current: URL?, recorded: URL?)...) -> Bool {
            WallpaperOriginals.allRestorable(pairs.map { ($0.current, $0.recorded) }, ourFolders: [ours], fileExists: exists)
        }
        #expect(!can())
        #expect(can((picture, nil)))
        #expect(!can((moving, picture)))   // an old record does not bring back what is there now
        #expect(can((picture, moving)))
        #expect(can((mine, picture)))      // ours: the record counts
        #expect(!can((mine, moving)))
        #expect(!can((mine, gone)))
        #expect(!can((mine, mine)))
        #expect(!can((mine, nil)))
        #expect(!can((nil, picture)))
        #expect(!can((picture, nil), (moving, nil)))
    }

    // MARK: Restoring

    private func plan(_ originals: [String: URL], _ connected: [String: URL?]) -> RestorePlan {
        RestorePlan(originals: originals, connected: connected, ourFolders: [ours], fileExists: exists)
    }

    @Test func onlyOurOwnPicturesAreReplacedWhenRestoring() {
        let plan = plan(
            ["here": picture, "hereMoving": moving, "hereGone": gone, "hereOurs": mine,
             "chosen": picture, "chosenMoving": picture, "unknown": picture, "away": picture, "awayMoving": moving],
            ["here": mine, "hereMoving": mine, "hereGone": mine, "hereOurs": mine,
             "reset": mine,                                    // ours, but nothing was recorded
             "chosen": URL(fileURLWithPath: "/Users/x/new.jpg"),   // the user has picked something else since
             "chosenMoving": moving, "unknown": nil, "untouched": picture])
        #expect(plan.now == ["here": picture])
        #expect(plan.byHand == ["hereGone", "hereMoving", "hereOurs", "reset"])
        #expect(plan.later == ["away", "awayMoving"])
    }

    /// Plugged in again, a screen that does not show our picture any more is not touched.
    @Test func aReconnectedScreenIsOnlyRestoredWhenItShowsOurPicture() {
        #expect(plan(["A": picture], ["A": mine]).now == ["A": picture])
        #expect(plan(["A": moving], ["A": mine]).byHand == ["A"])
        for other in [moving, URL(fileURLWithPath: "/Users/x/new.jpg"), picture] {
            let plan = plan(["A": picture], ["A": other])
            #expect(plan.now.isEmpty && plan.later.isEmpty && plan.byHand.isEmpty)
        }
    }

    @Test func somethingToRestore() {
        #expect(!plan([:], [:]).hasWork(pending: []))
        #expect(!plan([:], ["a": picture, "b": nil]).hasWork(pending: []))
        #expect(!plan(["a": picture], ["a": moving]).hasWork(pending: []))   // the user has something else there now
        #expect(plan(["a": picture], ["a": mine]).hasWork(pending: []))
        #expect(plan([:], ["a": mine]).hasWork(pending: []))
        #expect(plan(["away": picture], [:]).hasWork(pending: []))
        #expect(!plan(["away": picture], [:]).hasWork(pending: ["away"]))    // asked for already
    }

    @Test func restoringSwitchesOffAndForgets() {
        var s = AppSettings()
        s.answerWallpaper(sync: true)
        s.originalWallpapers = ["here": picture, "hand": moving, "away": picture]
        s.beginRestore(plan(s.originalWallpapers, ["here": mine, "hand": mine]))
        #expect(s.wallpaperAnswered && !s.wallpaperSync)
        #expect(s.pendingWallpaperRestores == ["away"])
        // Forgotten only once it is really back.
        #expect(s.originalWallpapers.keys.sorted() == ["away", "hand", "here"])
        s.endRestore("here", restored: true)
        #expect(s.originalWallpapers.keys.sorted() == ["away", "hand"])
        s.endRestore("away", restored: true)
        #expect(s.originalWallpapers.keys.sorted() == ["hand"] && s.pendingWallpaperRestores.isEmpty)
        // "hand" is up to the user. It can be asked for again until there is something else on screen.
        #expect(plan(s.originalWallpapers, ["hand": mine]).hasWork(pending: []))
        #expect(!plan(s.originalWallpapers, ["hand": picture]).hasWork(pending: []))
    }

    /// A screen is back that was not connected when restoring was asked for. It gets one try, but what could
    /// not be restored stays on record: its drive may come later, or macOS may not have caught up yet.
    @Test(arguments: [
        (shows: "ours", original: "there", worked: true, kept: false),
        (shows: "ours", original: "there", worked: false, kept: true),    // the restore failed
        (shows: "ours", original: "gone", worked: true, kept: true),      // the picture's file is missing
        (shows: "other", original: "there", worked: true, kept: true),    // the screen shows another wallpaper
    ])
    func onlyWhatIsBackIsForgotten(_ c: (shows: String, original: String, worked: Bool, kept: Bool)) {
        let original = c.original == "gone" ? gone : picture
        var s = AppSettings()
        s.originalWallpapers = ["A": original, "B": picture]
        s.pendingWallpaperRestores = ["A", "B"]
        let plan = plan(["A": original], ["A": c.shows == "ours" ? mine : moving])
        s.endRestore("A", restored: plan.now["A"] != nil && c.worked)
        #expect(s.originalWallpapers["A"] == (c.kept ? original : nil))
        #expect(s.pendingWallpaperRestores == ["B"])
        #expect(s.originalWallpapers["B"] == picture)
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

    @Test func agreeingCountsOnlyWhereSomethingWouldBeLost() {
        var a = WallpaperAgreements()
        a.agree(on: ["B": .unrestorable, "A": .unrestorable, "C": .restorable, "D": .ours, "E": .unknown])
        #expect(a.screens == ["A", "B"])
        a.agree(on: ["F": .unrestorable, "A": .unrestorable])
        #expect(a.screens == ["A", "B", "F"])
        a.keep(only: ["B", "C"])
        #expect(a.screens == ["B"])
    }

    /// One yes, one attempt: a moving wallpaper chosen afterwards, with sync still on, is left alone.
    @Test func anAgreementIsUsedUp() {
        var a = WallpaperAgreements()
        func may(_ current: CurrentWallpaper) -> WallpaperDecision { decide(current: current, agreed: a.screens.contains("A")) }
        a.agree(on: ["A": .unrestorable, "B": .unrestorable])
        #expect(may(.unrestorable) == .change)
        a.attempted("A", since: a.screens)
        #expect(a.screens == ["B"])
        #expect(may(.ours) == .change)
        #expect(may(.restorable) == .change)
        #expect(may(.unrestorable) == .leaveAlone(.notAgreed))
    }

    /// A refresh that was under way already does not use up a yes that came after it started.
    @Test func aLaterAgreementOutlastsARefreshUnderWay() {
        var a = WallpaperAgreements()
        a.agree(on: ["A": .unrestorable])
        let started = a.screens
        a.agree(on: ["B": .unrestorable])
        a.attempted("A", since: started)
        a.attempted("B", since: started)
        #expect(a.screens == ["B"])
        a.attempted("B", since: a.screens)
        #expect(a.screens.isEmpty)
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
