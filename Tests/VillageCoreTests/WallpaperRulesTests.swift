import Foundation
import Testing
@testable import VillageCore

private let folder = URL(fileURLWithPath: "/Users/x/Library/Application Support/DesktopVillage/Wallpapers", isDirectory: true)
private func ours(_ name: String) -> URL { folder.appendingPathComponent(name + ".png") }
private let moving = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")
private let gone = URL(fileURLWithPath: "/Users/x/gone.jpg")
private func picture(_ name: String) -> URL { URL(fileURLWithPath: "/Users/x/Pictures/\(name).jpg") }

private func on(_ key: String, _ url: URL?) -> DisplayWallpaper { DisplayWallpaper(key: key, url: url, isShown: true) }
private func off(_ key: String, _ url: URL?) -> DisplayWallpaper { DisplayWallpaper(key: key, url: url, isShown: false) }

private func agreedSettings() -> AppSettings {
    var s = AppSettings()
    s.answerWallpaper(sync: true)
    return s
}

private func rules(_ displays: DisplayWallpaper..., settings: AppSettings = agreedSettings(), agreed: [String: URL] = [:],
                   development: [String: String] = [:], fileIsPending: @escaping (URL) -> Bool = { _ in false }) -> WallpaperRules {
    WallpaperRules(displays: displays, settings: settings, development: DevelopmentRun(environment: development),
                   agreed: agreed, ourFolders: [folder], fileExists: { $0 != gone }, fileIsPending: fileIsPending)
}

/// A Mac with several displays, and an app that goes by the rules the way WallpaperManager does.
private struct FakeMac {
    enum World: CaseIterable { case everyChangeSpreads, onlyTheFirstSpreads, nothingSpreads }

    let world: World
    var displays: [DisplayWallpaper]
    var unplugged: [DisplayWallpaper] = []
    var settings = AppSettings()
    var tries: [String: Int] = [:]
    var agreed: [String: URL] = [:]
    var changes: [String] = []
    private var count = 0

    init(_ world: World, _ displays: DisplayWallpaper...) {
        self.world = world
        self.displays = displays
    }

    var rules: WallpaperRules {
        WallpaperRules(displays: displays, settings: settings, development: DevelopmentRun(environment: [:]), agreed: agreed,
                       tries: tries, ourFolders: [folder], fileExists: { $0 != gone })
    }

    func shows(_ key: String) -> URL? { (displays + unplugged).first { $0.key == key }?.url }

    /// The app has had the time to look at what is there.
    mutating func look() { settings.seenDisplays = rules.seeing(names: [:], looks: [:]) }

    mutating func unplug(_ key: String) {
        look()
        unplugged.append(displays.remove(at: displays.firstIndex { $0.key == key }!))
    }

    mutating func plugIn(_ key: String) {
        displays.append(unplugged.remove(at: unplugged.firstIndex { $0.key == key }!))
        look()
    }

    /// The user picks a wallpaper.
    mutating func pick(_ url: URL?, on key: String) {
        displays[displays.firstIndex { $0.key == key }!].url = url
    }

    /// The user clicks "마을로 맞추기".
    mutating func yes() {
        agreed = rules.agreement
        settings.answerWallpaper(sync: true)
        refresh()
    }

    /// One attempt to show the village on every display that has it.
    mutating func refresh() {
        for target in displays where target.isShown && rules.mayMatch(target.key) == .change {
            count += 1
            change(target.key, to: ours("\(target.key)-\(count % 2 == 0 ? "a" : "b")"))
        }
        agreed = [:]
    }

    /// The user clicks "원래 배경화면으로 되돌리기". Returns what is left to the user; nil when it was stopped.
    mutating func restore() -> [String]? {
        tries = [:]
        settings = rules.startingRestore
        return continueRestore()
    }

    /// With `quitAfter`, the app is quit after that many changes, and started again later.
    mutating func continueRestore(quitAfter: Int? = nil) -> [String]? {
        defer { agreed = [:] }
        while true {
            var r = rules
            let step = r.nextRestore()
            tries = r.tries
            switch step {
            case .putBack(let key, let url):
                #expect(rules.mayRestore(key) == .change)
                change(key, to: url)
                if changes.count > 50 { Issue.record("loops"); return nil }
                if changes.count == quitAfter { restart(); return nil }
            case .finished:
                let end = r.finishingRestore()
                settings = end.settings
                tries = [:]
                return end.byHand
            case .stopped, .nothing: return nil
            }
        }
    }

    /// Only the settings are still there.
    mutating func restart() {
        tries = [:]
        agreed = [:]
    }

    private mutating func change(_ key: String, to url: URL) {
        settings.originalWallpapers.merge(rules.toRecord) { $1 }
        // Nothing may change that the app could lose track of.
        #expect(rules.toRecord.isEmpty)
        let before = displays
        let spreads = world == .everyChangeSpreads || world == .onlyTheFirstSpreads && changes.isEmpty
        for i in displays.indices where spreads || displays[i].key == key { displays[i].url = url }
        if spreads { for i in unplugged.indices { unplugged[i].url = url } }
        changes.append(key)
        var r = rules
        r.learn(from: before, changing: key, to: url)
        settings = r.settings
        tries = r.tries
    }
}

@Suite struct WallpaperRulesTests {
    // MARK: The incident

    /// Three displays with moving wallpapers, the village on one: changing that one changed them all.
    @Test(arguments: FakeMac.World.allCases)
    fileprivate func threeMovingWallpapersAndOneVillage(world: FakeMac.World) {
        var mac = FakeMac(world, on("LG", moving), off("H27", moving), off("built-in", moving))
        mac.settings.onboardingShown = true
        mac.refresh()
        #expect(mac.changes.isEmpty)
        // Nor does the answer alone, without the warning, change anything.
        mac.settings.answerWallpaper(sync: true)
        mac.refresh()
        #expect(mac.changes.isEmpty && mac.settings.originalWallpapers.isEmpty)
        #expect(mac.rules.mayMatch("LG") == .leaveAlone(.stopped(by: ["H27", "LG", "built-in"])))
        #expect(mac.rules.matchStoppers == ["H27", "LG", "built-in"])
        // The question names them all, and the yes covers them all.
        #expect(mac.rules.byHand == ["H27", "LG", "built-in"])
        mac.yes()
        #expect(mac.changes == ["LG"])
        #expect(mac.settings.originalWallpapers == ["LG": moving, "H27": moving, "built-in": moving])
        #expect(mac.rules.matchStoppers.isEmpty)
    }

    /// What the incident left behind: our picture everywhere, and a record for one display only.
    @Test func restoringAfterTheIncident() {
        var mac = FakeMac(.everyChangeSpreads, on("LG", ours("LG-a")), off("H27", ours("LG-a")), off("built-in", ours("LG-a")))
        mac.settings = agreedSettings()
        mac.settings.originalWallpapers = ["LG": moving]
        #expect(mac.rules.byHand == ["H27", "LG", "built-in"])
        #expect(mac.restore() == ["H27", "LG", "built-in"])
        #expect(mac.changes.isEmpty)
        #expect(mac.settings.originalWallpapers == ["LG": moving])
    }

    // MARK: Who stops a change

    @Test func aDisplayPassesOnlyForAReason() {
        func stops(_ other: DisplayWallpaper, agreed: [String: URL] = [:], settings: AppSettings = agreedSettings()) -> Bool {
            rules(on("A", ours("A-a")), other, settings: settings, agreed: agreed).mayMatch("A") == .leaveAlone(.stopped(by: ["B"]))
        }
        #expect(!stops(off("B", ours("A-a"))))
        #expect(!stops(on("B", picture("b"))))
        #expect(stops(off("B", picture("b"))))     // restorable, but the village has no business there
        #expect(stops(on("B", moving)))
        #expect(stops(off("B", moving)))
        #expect(stops(on("B", gone)))
        #expect(stops(on("B", nil)))
        #expect(!stops(off("B", picture("b")), agreed: ["B": picture("b")]))
        #expect(!stops(off("B", moving), agreed: ["B": moving]))
        #expect(stops(off("B", moving), agreed: ["B": picture("b")]))   // the yes was about another wallpaper
        var known = agreedSettings()
        known.unreachedDisplays = ["B"]
        #expect(!stops(off("B", moving), settings: known))
        #expect(stops(off("B", nil), settings: known))
    }

    /// That changes elsewhere do not reach a display says nothing about a change of its own.
    @Test func notBeingReachedDoesNotCountForTheTargetItself() {
        var s = agreedSettings()
        s.unreachedDisplays = ["A", "B"]
        let r = rules(on("A", picture("a")), on("B", moving), settings: s)
        #expect(r.mayMatch("A") == .change)
        #expect(r.mayMatch("B") == .leaveAlone(.stopped(by: ["B"])))
        #expect(r.matchStoppers == ["B"])
    }

    @Test func matchingNeedsAnAnswerSyncAndAVisibleDisplay() {
        #expect(rules(on("A", picture("a"))).mayMatch("A") == .change)
        #expect(rules(on("A", picture("a")), settings: AppSettings()).mayMatch("A") == .leaveAlone(.notAnswered))
        var no = AppSettings()
        no.answerWallpaper(sync: false)
        #expect(rules(on("A", ours("A-a")), settings: no, agreed: ["A": ours("A-a")]).mayMatch("A") == .leaveAlone(.syncOff))
        #expect(rules(off("A", ours("A-a"))).mayMatch("A") == .leaveAlone(.screenOff))
        #expect(rules(on("A", ours("A-a"))).mayMatch("B") == .leaveAlone(.screenOff))   // unplugged
    }

    @Test func restoringNeedsSyncToBeOffAndSomethingToPutBack() {
        var s = AppSettings()
        s.originalWallpapers = ["A": picture("a"), "B": picture("b")]
        s.pendingWallpaperRestores = ["A"]
        s.wallpaperAnswered = true
        var on = rules(off("A", ours("A-a")), settings: s)
        #expect(on.mayRestore("A") == .leaveAlone(.syncOn) && on.nextRestore() == .nothing)
        s.wallpaperSync = false
        #expect(rules(off("A", ours("A-a")), settings: s).mayRestore("A") == .change)
        var reached = rules(off("A", picture("b")), settings: s)
        #expect(reached.mayRestore("A") == .leaveAlone(.nothingToPutBack))   // the user's choice
        reached.tries = ["A": 0]
        #expect(reached.mayRestore("A") == .change)                          // put there by this restore
        #expect(rules(off("A", picture("a")), settings: s).mayRestore("A") == .leaveAlone(.nothingToPutBack))
        #expect(rules(off("A", picture("new")), settings: s).mayRestore("A") == .leaveAlone(.nothingToPutBack))
        #expect(rules(off("B", ours("B-a")), settings: s).mayRestore("B") == .leaveAlone(.nothingToPutBack))   // nobody asked
        #expect(rules(off("A", ours("A-a")), off("C", moving), settings: s).mayRestore("A") == .leaveAlone(.stopped(by: ["C"])))
        s.wallpaperAnswered = false
        #expect(rules(off("A", ours("A-a")), settings: s).mayRestore("A") == .leaveAlone(.notAnswered))
    }

    #if !DV_RELEASE
    /// Whatever else is true, development runs never change the wallpaper.
    @Test func developmentRunsNeverChangeTheWallpaper() {
        for env in [["DV_DATA_DIR": "/tmp/x"], ["DV_DEMO_LEVEL": "5"], ["DV_DATA_DIR": "", "DV_DEMO_SKY": "night"]] {
            for url in [ours("A-a"), picture("a"), moving, nil] {
                for bits in 0..<16 {
                    var s = AppSettings()
                    s.wallpaperAnswered = bits & 1 == 0
                    s.wallpaperSync = bits & 2 == 0
                    s.originalWallpapers = ["A": picture("a")]
                    if bits & 8 == 0 { s.pendingWallpaperRestores = ["A"] }
                    let display = bits & 4 == 0 ? on("A", url) : off("A", url)
                    let r = rules(display, settings: s, agreed: ["A": url ?? moving], development: env)
                    for decision in [r.mayMatch("A"), r.mayRestore("A")] {
                        guard case .dryRun = decision else { Issue.record("\(env) \(bits): \(decision)"); continue }
                    }
                }
            }
        }
        let env = ["DV_DATA_DIR": "/tmp/x"]
        #expect(rules(on("A", picture("a")), development: env).mayMatch("A") == .dryRun(nil))
        #expect(rules(on("A", moving), development: env).mayMatch("A") == .dryRun(.stopped(by: ["A"])))
    }
    #endif

    // MARK: Wallpapers picked later

    /// The village is off there, so the app has no business overwriting it.
    @Test(arguments: [moving, picture("new")])
    func aWallpaperPickedWhereTheVillageIsOffIsNotOverwritten(new: URL) {
        var mac = FakeMac(.everyChangeSpreads, on("A", picture("a")), off("B", picture("b")))
        mac.yes()
        #expect(mac.changes == ["A"])
        mac.refresh()
        #expect(mac.changes == ["A", "A"])   // ours everywhere: no more questions
        mac.pick(new, on: "B")
        mac.refresh()
        #expect(mac.changes.count == 2 && mac.shows("B") == new)
        #expect(mac.rules.matchStoppers == ["B"])
        mac.yes()
        #expect(mac.changes.count == 3 && mac.settings.originalWallpapers["B"] == new)
    }

    /// The yes is good for one attempt, even one that came to nothing.
    @Test func aYesIsUsedUp() {
        var mac = FakeMac(.everyChangeSpreads, on("A", moving), off("B", moving))
        mac.yes()
        for key in ["A", "B"] {
            mac.pick(moving, on: key)
            let before = mac.changes.count
            mac.refresh()
            #expect(mac.changes.count == before && mac.rules.matchStoppers == [key])
            mac.yes()
        }
        mac.pick(nil, on: "A")
        mac.yes()
        mac.pick(moving, on: "A")
        let before = mac.changes.count
        mac.refresh()
        #expect(mac.changes.count == before)
    }

    /// Where a change stays on its display, the others are left out of it from then on.
    @Test func changesThatDoNotSpreadGoOnWithoutQuestions() {
        var mac = FakeMac(.nothingSpreads, on("A", moving), off("B", moving), off("C", picture("c")))
        mac.yes()
        #expect(mac.shows("B") == moving && mac.shows("C") == picture("c"))
        #expect(mac.settings.unreachedDisplays == ["B", "C"])
        for _ in 0..<3 { mac.refresh() }
        mac.pick(picture("b"), on: "B")
        mac.refresh()
        #expect(mac.changes.count == 5)
        #expect(mac.rules.matchStoppers.isEmpty)
        #expect(mac.settings.originalWallpapers == ["A": moving, "B": picture("b"), "C": picture("c")])
        // Their own display is another matter.
        mac.pick(moving, on: "A")
        mac.refresh()
        #expect(mac.changes.count == 5 && mac.rules.matchStoppers == ["A"])
    }

    @Test func onlyTheFirstChangeSpreading() {
        var mac = FakeMac(.onlyTheFirstSpreads, on("A", moving), off("B", moving))
        mac.yes()
        #expect(mac.shows("B") == mac.shows("A") && mac.settings.unreachedDisplays.isEmpty)
        mac.pick(moving, on: "B")
        mac.refresh()
        #expect(mac.changes.count == 1)   // not known yet, so it has to be asked
        mac.yes()
        #expect(mac.shows("B") == moving && mac.settings.unreachedDisplays == ["B"])
        mac.refresh()
        #expect(mac.changes.count == 3)
    }

    @Test(arguments: FakeMac.World.allCases)
    fileprivate func aMonitorPluggedInLater(world: FakeMac.World) {
        var mac = FakeMac(world, on("A", moving))
        mac.yes()
        mac.displays.append(off("B", moving))
        mac.refresh()
        #expect(mac.changes == ["A"] && mac.shows("B") == moving)
        #expect(mac.rules.matchStoppers == ["B"])
        // Unplugged again, it needs the yes all the same.
        mac.unplug("B")
        mac.refresh()
        #expect(mac.changes == ["A"] && mac.shows("B") == moving)
        #expect(mac.rules.matchStoppers == ["B"])
        mac.yes()
        #expect(mac.changes == ["A", "A"])
        // One that already shows our picture neither.
        mac.displays.append(off("C", ours("A-a")))
        mac.refresh()
        #expect(mac.changes.count == 3 && mac.settings.originalWallpapers == ["A": moving, "B": moving])
    }

    /// Plugged in between the question and the attempt: the yes was not about this one.
    @Test func aMonitorPluggedInAfterTheYes() {
        var mac = FakeMac(.everyChangeSpreads, on("A", moving))
        mac.settings = agreedSettings()
        mac.agreed = mac.rules.agreement
        mac.displays.append(off("B", moving))
        mac.refresh()
        #expect(mac.changes.isEmpty && mac.agreed.isEmpty)
    }

    /// Only pictures the user could have back are looked for: nothing else would be of use.
    @Test func theFilesThatMatter() {
        var s = agreedSettings()
        s.originalWallpapers = ["B": picture("b"), "C": moving]
        s.seenDisplays = ["D": SeenDisplay(name: "D", wallpaper: gone, isShown: true)]
        #expect(rules(on("A", picture("a")), on("B", ours("B-a")), on("E", nil), settings: s).files == [picture("a"), picture("b"), gone])
    }

    // MARK: Displays that are not connected

    /// The village is switched on with only the built-in display there: the picture on the big one is not lost.
    @Test(arguments: FakeMac.World.allCases)
    fileprivate func aPictureOnAnUnpluggedDisplayComesBack(world: FakeMac.World) {
        var mac = FakeMac(world, on("built-in", ours("built-in-a")), on("LG", picture("lg")))
        mac.unplug("LG")
        mac.yes()
        #expect(mac.changes == ["built-in"])
        #expect(mac.settings.originalWallpapers == ["LG": picture("lg")])
        mac.refresh()
        #expect(mac.changes.count == 2)
        #expect(mac.rules.canRestore)
        mac.plugIn("LG")
        #expect(mac.restore() != nil)
        #expect(mac.shows("LG") == picture("lg"))
    }

    /// Asked for while it is away, the restore is done when it is back.
    @Test func restoringBeforeTheDisplayIsBack() {
        var mac = FakeMac(.everyChangeSpreads, on("A", picture("a")), on("B", picture("b")))
        mac.unplug("B")
        mac.yes()
        #expect(mac.shows("B") == mac.shows("A"))
        mac.settings = mac.rules.startingRestore
        mac.plugIn("B")
        #expect(mac.settings.pendingWallpaperRestores == ["A", "B"])
        #expect(mac.continueRestore() == ["A"])   // both cannot be had where changes spread
        #expect(mac.shows("B") == picture("b"))
    }

    @Test(arguments: [moving, gone])
    func anUnpluggedDisplayThatCannotBeRestoredNeedsAYes(wallpaper: URL) {
        var mac = FakeMac(.everyChangeSpreads, on("A", picture("a")), on("B", wallpaper))
        mac.unplug("B")
        mac.settings.answerWallpaper(sync: true)
        mac.refresh()
        #expect(mac.changes.isEmpty && mac.shows("B") == wallpaper)
        #expect(mac.rules.mayMatch("A") == .leaveAlone(.stopped(by: ["B"])))
        #expect(mac.rules.matchStoppers == ["B"] && mac.rules.byHand == ["B"])
        mac.yes()
        #expect(mac.changes == ["A"] && mac.settings.originalWallpapers == ["A": picture("a"), "B": wallpaper])
        // That was all there was to lose.
        #expect(mac.rules.matchStoppers.isEmpty && mac.rules.byHand.isEmpty)
        mac.refresh()
        #expect(mac.changes.count == 2)
        // A new one, chosen while it was connected, is another matter.
        mac.plugIn("B")
        mac.pick(wallpaper, on: "B")
        mac.unplug("B")
        mac.refresh()
        #expect(mac.changes.count == 2 && mac.rules.matchStoppers == ["B"])
    }

    @Test func anUnpluggedDisplayPassesOnlyForAReason() {
        func stops(_ url: URL, isShown: Bool = false, covered: Bool = false, agreed: [String: URL] = [:],
                   unreached: [String] = []) -> Bool {
            var s = agreedSettings()
            s.seenDisplays = ["B": SeenDisplay(name: "B", wallpaper: url, isShown: isShown, mayBeCovered: covered)]
            s.unreachedDisplays = unreached
            return rules(on("A", ours("A-a")), settings: s, agreed: agreed).mayMatch("A") == .leaveAlone(.stopped(by: ["B"]))
        }
        #expect(!stops(ours("A-a")))
        #expect(!stops(picture("b"), isShown: true))
        #expect(stops(picture("b")))   // the village has no business there
        #expect(!stops(picture("b"), agreed: ["B": picture("b")]))
        #expect(stops(moving, isShown: true))
        #expect(stops(moving, agreed: ["B": picture("b")]))
        #expect(!stops(moving, covered: true))
        #expect(!stops(moving, unreached: ["B"]))
    }

    /// Restoring can reach it just as well.
    @Test func restoringAsksForAnUnpluggedDisplayToo() {
        var mac = FakeMac(.everyChangeSpreads, on("A", picture("a")))
        mac.yes()
        mac.unplugged = [off("B", moving)]
        mac.plugIn("B")
        mac.unplug("B")
        #expect(mac.restore() == nil && mac.rules.restoreStoppers == ["B"] && mac.shows("B") == moving)
        mac.agreed = mac.rules.agreement
        #expect(mac.continueRestore() == [])
        #expect(mac.shows("A") == picture("a") && mac.settings.originalWallpapers == ["B": moving])
    }

    /// Unplugged in the middle of a restore, it may show what belongs to another display.
    @Test func anotherDisplaysPictureIsNotRecordedForAnUnpluggedOne() {
        var s = AppSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": picture("a"), "B": picture("b")]
        s.pendingWallpaperRestores = ["A", "B"]
        s.seenDisplays = ["B": SeenDisplay(name: "B", wallpaper: picture("a"), isShown: true)]
        #expect(rules(on("A", ours("A-a")), settings: s).toRecord.isEmpty)
        s.seenDisplays["B"]?.wallpaper = picture("new")
        #expect(rules(on("A", ours("A-a")), settings: s).toRecord == ["B": picture("new")])
    }

    @Test func aConnectedDisplayGoesByWhatItShowsNow() {
        var s = agreedSettings()
        s.seenDisplays = ["A": SeenDisplay(name: "A", wallpaper: moving, isShown: true)]
        let r = rules(on("A", picture("a")), settings: s)
        #expect(r.mayMatch("A") == .change && r.toRecord == ["A": picture("a")] && r.byHand.isEmpty)
    }

    @Test func whatIsRememberedOfADisplay() {
        var s = agreedSettings()
        let away = SeenDisplay(name: "TV", wallpaper: moving, isShown: false, mayBeCovered: true)
        s.seenDisplays = ["A": away, "TV": away, "unknown": away]
        let seen = rules(on("A", picture("a")), off("unknown", nil), settings: s).seeing(names: ["A": "LG"], looks: ["A": fit])
        #expect(seen == ["A": SeenDisplay(name: "LG", wallpaper: picture("a"), look: fit, isShown: true),
                         "TV": away, "unknown": away])
    }

    /// How it was shown goes on record along with the picture.
    @Test func theLookOfAnUnpluggedDisplayIsRecorded() {
        var s = agreedSettings()
        s.seenDisplays = ["B": SeenDisplay(name: "B", wallpaper: picture("b"), look: fit, isShown: true)]
        let recorded = rules(on("A", ours("A-a")), settings: s).recording([:])
        #expect(recorded.originalWallpapers == ["B": picture("b")] && recorded.originalWallpaperLooks == ["B": fit])
    }

    // MARK: What a look after a change tells

    private func look(_ before: URL?, _ after: URL?, target: URL? = ours("A-b"), known: [String] = []) -> [String] {
        var s = agreedSettings()
        s.unreachedDisplays = known
        var r = rules(on("A", target), off("B", after), settings: s)
        r.learn(from: [on("A", picture("a")), off("B", before)], changing: "A", to: ours("A-b"))
        return r.settings.unreachedDisplays
    }

    @Test func whoIsReachedByAChange() {
        #expect(look(moving, moving) == ["B"])
        #expect(look(moving, moving, known: ["B"]) == ["B"])
        #expect(look(moving, ours("A-b")) == [])
        #expect(look(moving, ours("A-b"), known: ["B"]) == [])
        #expect(look(ours("A-a"), ours("A-a")) == [])             // ours before: says nothing
        #expect(look(moving, picture("new")) == [])               // the user has just picked it
        #expect(look(nil, moving) == [])
        #expect(look(moving, nil) == [])
        // The change itself is not to be seen yet, so what the others show says nothing.
        #expect(look(moving, moving, target: picture("a")) == [])
        #expect(look(moving, moving, target: nil) == [])
    }

    @Test func aDisplayUnpluggedMeanwhileTellsNothing() {
        var r = rules(on("A", ours("A-b")))
        r.learn(from: [on("A", moving), off("B", moving)], changing: "A", to: ours("A-b"))
        #expect(r.settings.unreachedDisplays.isEmpty)
        var late = rules(on("A", ours("A-b")), off("B", moving))
        late.learn(from: [on("A", moving)], changing: "A", to: ours("A-b"))
        #expect(late.settings.unreachedDisplays.isEmpty)
    }

    /// It has the very picture that was put on the other one, so it would look the same either way.
    @Test func theSamePictureTellsNothing() {
        var s = AppSettings()
        s.answerWallpaper(sync: false)
        var r = rules(on("A", picture("a")), off("B", picture("a")), settings: s)
        r.learn(from: [on("A", ours("A-a")), off("B", picture("a"))], changing: "A", to: picture("a"))
        #expect(r.settings == s && r.tries.isEmpty)
    }

    /// At any time: a picture made for another display can only have come with a change of that one.
    @Test func ourPictureOfAnotherDisplayMeansItIsReached() {
        var s = agreedSettings()
        s.unreachedDisplays = ["A", "B", "C", "away"]
        let r = rules(on("A", ours("A-a")), off("B", ours("A-a")), on("C", moving), settings: s)
        #expect(r.reachedDisplays == ["B"])
    }

    // MARK: Records

    @Test func everythingAChangeMightReachIsRecorded() {
        var s = agreedSettings()
        s.originalWallpapers = ["A": picture("old"), "C": picture("c"), "D": picture("d")]
        let r = rules(on("A", picture("a")), off("B", moving), off("C", picture("c")), off("D", ours("A-a")), off("E", nil), settings: s)
        #expect(r.toRecord == ["A": picture("a"), "B": moving])
    }

    /// While restoring, another display's wallpaper is not mistaken for the display's own.
    @Test func aWallpaperThatCameFromAnotherDisplayIsNotRecorded() {
        var s = AppSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": picture("a"), "B": picture("b"), "C": picture("c")]
        s.pendingWallpaperRestores = ["A", "B"]
        var r = rules(off("A", picture("a")), off("B", picture("a")), off("C", picture("a")), settings: s)
        r.tries = ["A": 1, "B": 0]
        #expect(r.toRecord == ["C": picture("a")])   // C has nothing to do with it: the user's choice
    }

    @Test func ourOwnPicturesAreNeverTheOriginal() {
        func recorded(_ url: URL) -> Bool { !rules(on("A", url)).toRecord.isEmpty }
        #expect(!recorded(ours("A-a")))
        #expect(!recorded(URL(fileURLWithPath: ours("A-a").path.lowercased())))
        #expect(!recorded(URL(fileURLWithPath: folder.path + "/../Wallpapers/A-a.png")))
        #expect(recorded(URL(fileURLWithPath: folder.path + "2/a.png")))
    }

    /// What the question warns about.
    @Test func byHandGoesByWhatIsOnScreenNow() {
        func byHand(_ url: URL?, recorded: URL? = nil) -> Bool {
            var s = AppSettings()
            s.originalWallpapers["A"] = recorded
            return rules(off("A", url), settings: s).byHand == ["A"]
        }
        #expect(!byHand(picture("a")))
        #expect(byHand(moving, recorded: picture("a")))   // an old record does not bring back what is there now
        #expect(!byHand(picture("a"), recorded: moving))
        #expect(!byHand(ours("A-a"), recorded: picture("a")))
        #expect(byHand(ours("A-a"), recorded: moving))
        #expect(byHand(ours("A-a"), recorded: gone))
        #expect(byHand(ours("A-a"), recorded: ours("A-b")))
        #expect(byHand(ours("A-a")))
        #expect(byHand(nil, recorded: picture("a")))
    }

    // MARK: Restoring

    private func matched(_ world: FakeMac.World, _ displays: DisplayWallpaper...) -> FakeMac {
        var mac = FakeMac(world, displays[0])
        mac.displays = displays
        mac.yes()
        mac.changes = []
        return mac
    }

    @Test func twoOriginalsWhereChangesStayWhereTheyAre() {
        var mac = matched(.nothingSpreads, on("A", picture("a")), on("B", picture("b")))
        #expect(mac.restore() == [])
        #expect(mac.shows("A") == picture("a") && mac.shows("B") == picture("b"))
        #expect(mac.changes == ["A", "B"])
        #expect(mac.settings.originalWallpapers.isEmpty && mac.settings.pendingWallpaperRestores.isEmpty)
        #expect(!mac.rules.canRestore)
    }

    /// Both cannot be had. Each gets its two tries, and the one that loses stays on record.
    @Test func twoOriginalsWhereChangesSpread() {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")), off("B", picture("b")))
        #expect(mac.restore() == ["A"])
        #expect(mac.changes == ["A", "B", "A", "B"])
        #expect(mac.shows("A") == picture("b") && mac.shows("B") == picture("b"))
        #expect(mac.settings.originalWallpapers == ["A": picture("a")])
        #expect(mac.settings.pendingWallpaperRestores.isEmpty)
        // And that was that.
        #expect(mac.continueRestore() == nil && mac.changes.count == 4)
    }

    @Test func twoOriginalsWhereOnlyTheFirstChangeSpreads() {
        var mac = matched(.onlyTheFirstSpreads, on("A", picture("a")), off("B", picture("b")))
        #expect(mac.restore() == [])
        #expect(mac.shows("A") == picture("a") && mac.shows("B") == picture("b"))
        #expect(mac.settings.originalWallpapers.isEmpty)
    }

    @Test(arguments: FakeMac.World.allCases)
    fileprivate func restoringNeverLoops(world: FakeMac.World) {
        var mac = matched(world, off("A", picture("a")), on("B", picture("b")), on("C", picture("c")), off("D", moving))
        #expect(mac.restore() != nil)
        #expect(mac.changes.count <= 6)
    }

    /// The same picture on both: one change may do for both.
    @Test func oneOriginalOnTwoDisplays() {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")), off("B", picture("a")))
        #expect(mac.restore() == [])
        #expect(mac.changes == ["A"] && mac.settings.originalWallpapers.isEmpty)
    }

    @Test func aMovingOneIsLeftToTheUser() {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")), off("B", moving))
        #expect(mac.restore() == ["B"])
        #expect(mac.changes == ["A"] && mac.settings.originalWallpapers == ["B": moving])
    }

    /// The change is reported to have worked, but the picture is not there.
    @Test func aRestoreThatDoesNotShowKeepsTheRecord() {
        var s = AppSettings()
        s.originalWallpapers = ["A": picture("a")]
        s.wallpaperAnswered = true
        var r = rules(off("A", ours("A-a")), settings: s)
        r.settings = r.startingRestore
        #expect(r.nextRestore() == .putBack("A", picture("a")))
        #expect(r.nextRestore() == .putBack("A", picture("a")))
        #expect(r.nextRestore() == .finished)
        let end = r.finishingRestore()
        #expect(end.byHand == ["A"] && end.settings.originalWallpapers == ["A": picture("a")])
        #expect(end.settings.pendingWallpaperRestores.isEmpty)
    }

    @Test func aFileStillBeingLookedForKeepsItsRestoreRequest() {
        var s = AppSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": picture("a"), "B": picture("b"), "C": moving]
        s.pendingWallpaperRestores = ["A", "B", "C"]
        var r = rules(on("A", ours("A-a")), on("B", picture("b")), on("C", ours("C-a")), settings: s,
                      fileIsPending: { $0 == picture("a") })
        #expect(r.nextRestore() == .finished)
        let end = r.finishingRestore()
        #expect(end.settings.pendingWallpaperRestores == ["A"])
        #expect(end.settings.originalWallpapers == ["A": picture("a"), "C": moving])
        #expect(end.byHand == ["C"])

        var waiting = rules(on("A", ours("A-a")), settings: end.settings, fileIsPending: { _ in true })
        #expect(waiting.nextRestore() == .nothing)
        // Once the file answers, the same saved request is actionable again.
        var back = rules(on("A", ours("A-a")), settings: end.settings)
        #expect(back.nextRestore() == .putBack("A", picture("a")))
    }

    @Test func aUserChosenWallpaperDoesNotWaitForAnUnusedOriginal() {
        var s = AppSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": picture("a")]
        s.pendingWallpaperRestores = ["A"]
        var r = rules(on("A", picture("new")), settings: s, fileIsPending: { _ in true })
        #expect(r.nextRestore() == .finished)
        #expect(r.finishingRestore().settings.pendingWallpaperRestores.isEmpty)
    }

    /// Restoring A could overwrite what the user has picked on B, where the village is off.
    @Test(arguments: [moving, picture("new")])
    func restoringAsksBeforeOverwritingANewWallpaper(new: URL) {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")), off("B", picture("b")))
        mac.pick(new, on: "B")
        #expect(mac.restore() == nil)
        #expect(mac.changes.isEmpty && mac.shows("B") == new && !mac.settings.wallpaperSync)
        #expect(mac.rules.restoreStoppers == ["B"])
        // Agreed: A gets its own back, and B too, unless only the user can do that.
        mac.agreed = mac.rules.agreement
        let byHand = mac.continueRestore()
        #expect(mac.settings.originalWallpapers.keys.sorted() == byHand)
        #expect(byHand == (new == moving ? ["B"] : ["A"]))
        #expect(mac.changes.count <= 4)
    }

    /// It is still the user's choice where it stays.
    @Test func aNewWallpaperThatIsNotReachedStays() {
        var mac = matched(.nothingSpreads, on("A", picture("a")), off("B", picture("b")))
        mac.pick(moving, on: "B")
        #expect(mac.restore() == [])
        #expect(mac.shows("A") == picture("a") && mac.shows("B") == moving && mac.changes == ["A"])
    }

    /// Plugged in since, so there is no record of it yet.
    @Test func aDisplayReachedForTheFirstTimeGetsItsWallpaperBack() {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")))
        mac.displays.append(on("B", picture("b")))
        #expect(mac.restore() == ["A"])   // both cannot be had
        #expect(mac.shows("B") == picture("b") && mac.changes == ["A", "B", "A", "B"])
    }

    /// Chosen again by hand, a moving one needs a new yes, even in the middle of a restore.
    @Test func aMovingWallpaperChosenAgainStopsARestore() {
        var s = AppSettings()
        s.originalWallpapers = ["A": picture("a"), "B": moving]
        s.wallpaperAnswered = true
        var r = rules(on("A", ours("A-a")), on("B", ours("A-a")), settings: s)
        r.settings = r.startingRestore
        #expect(r.nextRestore() == .putBack("A", picture("a")))
        r.displays[1].url = moving
        #expect(r.nextRestore() == .stopped(by: ["B"]))
    }

    /// Every moving wallpaper looks like the one on record for another display, but a restore never puts one up.
    @Test func aMovingWallpaperPickedWhileRestoringIsNotTakenForAnotherDisplays() {
        var mac = matched(.nothingSpreads, on("main", moving), on("H27T27", picture("h")))
        mac.displays.append(off("built-in", moving))
        #expect(mac.restore() == nil && mac.rules.restoreStoppers == ["built-in"])
        mac.pick(moving, on: "H27T27")
        mac.displays.removeLast()
        #expect(mac.continueRestore() == ["main"])
        #expect(mac.shows("H27T27") == moving && mac.changes.isEmpty)
    }

    /// Nor may the restore of another display cover it without a yes and a record.
    @Test func aMovingWallpaperPickedWhileRestoringStopsTheOthers() {
        var mac = matched(.everyChangeSpreads, on("main", moving), on("A", picture("a")), on("H27T27", picture("h")))
        mac.displays.append(off("built-in", moving))
        #expect(mac.restore() == nil)
        mac.pick(moving, on: "H27T27")
        mac.displays.removeLast()
        #expect(mac.continueRestore() == nil && mac.rules.restoreStoppers == ["H27T27"])
        #expect(mac.shows("H27T27") == moving && mac.changes.isEmpty)
        mac.agreed = mac.rules.agreement
        #expect(mac.continueRestore() == ["H27T27", "main"])
        #expect(mac.settings.originalWallpapers["H27T27"] == moving)
    }

    /// Whose wallpaper a display shows is not known any more, so nothing is changed. But the user is told.
    @Test(arguments: [(1, "B"), (2, "A"), (3, "B"), (4, "A")])
    func quittingWhileRestoringLosesNoDisplay(changes: Int, lost: String) {
        var mac = matched(.everyChangeSpreads, on("A", picture("a")), off("B", picture("b")))
        mac.settings = mac.rules.startingRestore
        #expect(mac.continueRestore(quitAfter: changes) == nil)
        #expect(mac.continueRestore() == [lost])
        #expect(mac.changes.count == changes)
        #expect(mac.settings.originalWallpapers == [lost: lost == "A" ? picture("a") : picture("b")])
        #expect(mac.settings.pendingWallpaperRestores.isEmpty)
    }

    @Test func aRestoreGoesOnAfterQuitting() {
        var mac = matched(.nothingSpreads, on("A", picture("a")), on("B", picture("b")))
        mac.settings = mac.rules.startingRestore
        #expect(mac.continueRestore(quitAfter: 1) == nil)
        #expect(mac.continueRestore() == [])
        #expect(mac.shows("A") == picture("a") && mac.shows("B") == picture("b") && mac.changes == ["A", "B"])
    }

    @Test func aWallpaperPickedWhileRestoringIsLeftAlone() {
        var mac = matched(.nothingSpreads, on("A", picture("a")), on("B", picture("b")))
        mac.settings = mac.rules.startingRestore
        mac.pick(picture("new"), on: "B")
        #expect(mac.continueRestore() == [])
        #expect(mac.shows("B") == picture("new") && mac.changes == ["A"])
    }

    /// A display that is back gets its wallpaper only if it shows our picture. What cannot be put back stays on record.
    @Test func aReconnectedDisplay() {
        func back(_ shows: URL?, original: URL) -> (mac: FakeMac, byHand: [String]?) {
            var mac = FakeMac(.nothingSpreads, off("A", shows))
            mac.settings.answerWallpaper(sync: false)
            mac.settings.originalWallpapers = ["A": original, "B": picture("b")]
            mac.settings.pendingWallpaperRestores = ["A", "B"]
            let byHand = mac.continueRestore()
            return (mac, byHand)
        }
        let restored = back(ours("A-a"), original: picture("a"))
        #expect(restored.byHand == [] && restored.mac.shows("A") == picture("a"))
        #expect(restored.mac.settings.originalWallpapers == ["B": picture("b")] && restored.mac.settings.pendingWallpaperRestores == ["B"])
        for original in [moving, gone] {
            let left = back(ours("A-a"), original: original)
            #expect(left.byHand == ["A"] && left.mac.settings.originalWallpapers["A"] == original)
            #expect(left.mac.settings.pendingWallpaperRestores == ["B"] && left.mac.changes.isEmpty)
        }
        let other = back(picture("new"), original: picture("a"))
        #expect(other.byHand == [] && other.mac.changes.isEmpty && other.mac.settings.originalWallpapers["A"] == picture("a"))
        let unknown = back(nil, original: picture("a"))
        #expect(unknown.byHand == nil && unknown.mac.settings.pendingWallpaperRestores == ["A", "B"])
    }

    /// The user has the same picture on both displays now, and one of them is out of date on record.
    @Test func theSamePictureOnTwoDisplaysIsNotMistakenForOurDoing() {
        var mac = matched(.nothingSpreads, on("A", picture("a")), on("B", picture("b")), on("C", picture("c")))
        mac.pick(picture("a"), on: "A")
        mac.pick(picture("a"), on: "B")
        #expect(mac.restore() == [])
        #expect(mac.shows("A") == picture("a") && mac.shows("B") == picture("a") && mac.shows("C") == picture("c"))
        #expect(mac.changes == ["C"])
    }

    @Test func startingToRestore() {
        var s = agreedSettings()
        s.originalWallpapers = ["here": picture("a"), "away": picture("b")]
        let new = rules(on("here", ours("here-a")), off("incident", ours("here-a")), off("mine", moving), settings: s).startingRestore
        #expect(new.wallpaperAnswered && !new.wallpaperSync)
        #expect(new.pendingWallpaperRestores == ["away", "here", "incident"])
        #expect(new.originalWallpapers == s.originalWallpapers)
    }

    @Test func somethingToRestore() {
        func can(_ displays: DisplayWallpaper..., originals: [String] = [], pending: [String] = []) -> Bool {
            var s = AppSettings()
            s.originalWallpapers = Dictionary(uniqueKeysWithValues: originals.map { ($0, picture("a")) })
            s.pendingWallpaperRestores = pending
            var r = rules(settings: s)
            r.displays = displays
            return r.canRestore
        }
        #expect(!can())
        #expect(!can(off("A", picture("x")), off("B", nil)))
        #expect(!can(off("A", moving), originals: ["A"]))   // the user has something else there now
        #expect(can(off("A", ours("A-a")), originals: ["A"]))
        #expect(can(off("A", ours("A-a"))))
        #expect(can(originals: ["away"]))
        #expect(!can(originals: ["away"], pending: ["away"]))   // asked for already
        #expect(!can(off("A", ours("A-a")), pending: ["A"]))
    }

    // MARK: How an original is shown

    private let fit = WallpaperLook(scaling: 3, clips: false, fill: [0, 0, 0, 1])
    private let fill = WallpaperLook(scaling: 3, clips: true, fill: nil)

    @Test func theLookIsRecordedWithTheWallpaper() {
        let recorded = rules(on("A", picture("a")), off("B", moving), on("C", ours("C-a"))).recording(["A": fit, "C": fill])
        #expect(recorded.originalWallpapers == ["A": picture("a"), "B": moving])
        #expect(recorded.originalWallpaperLooks == ["A": fit])   // macOS says nothing about B, and C is ours
    }

    @Test func aNewWallpaperReplacesTheOldLook() {
        var s = agreedSettings()
        s.originalWallpapers = ["A": picture("old"), "B": picture("b")]
        s.originalWallpaperLooks = ["A": fit, "B": fit]
        // Nothing is known about the look of A's new one.
        let recorded = rules(on("A", picture("a")), on("B", ours("B-a")), settings: s).recording([:])
        #expect(recorded.originalWallpapers == ["A": picture("a"), "B": picture("b")])
        #expect(recorded.originalWallpaperLooks == ["B": fit])
    }

    /// A match that failed left the record behind; the user has changed the look since.
    @Test func theLookOfARecordedWallpaperIsBroughtUpToDate() {
        var s = agreedSettings()
        s.originalWallpapers = ["A": picture("a")]
        s.originalWallpaperLooks = ["A": fit]
        #expect(rules(on("A", picture("a")), settings: s).recording(["A": fill]).originalWallpaperLooks == ["A": fill])
        #expect(rules(on("A", picture("a")), settings: s).recording([:]).originalWallpaperLooks == ["A": fit])
        // While restoring, it may be the look of another display's.
        s.answerWallpaper(sync: false)
        #expect(rules(on("A", picture("a")), settings: s).recording(["A": fill]).originalWallpaperLooks == ["A": fit])
    }

    @Test func theLookIsForgottenWithTheWallpaper() {
        var s = agreedSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": picture("a"), "B": picture("b")]
        s.originalWallpaperLooks = ["A": fit, "B": fill]
        s.pendingWallpaperRestores = ["A", "B"]
        let end = rules(on("A", picture("a")), on("B", ours("B-a")), settings: s).finishingRestore()
        #expect(end.settings.originalWallpapers == ["B": picture("b")])
        #expect(end.settings.originalWallpaperLooks == ["B": fill])
    }

    // MARK: A deleted original

    /// A picture that has been deleted since is still another display's, not the user's choice for this one.
    @Test func aDeletedFileDoesNotHideAMisplacedWallpaper() {
        var s = agreedSettings()
        s.answerWallpaper(sync: false)
        s.originalWallpapers = ["A": gone, "B": picture("b")]
        s.pendingWallpaperRestores = ["A", "B"]
        // A has been unplugged since.
        var r = rules(on("B", gone), settings: s)
        r.tries = ["A": 1, "B": 0]
        #expect(r.mayRestore("B") == .change)
        #expect(r.toRecord.isEmpty)
        let step = r.nextRestore()
        #expect(step == .putBack("B", picture("b")))
        // And where it cannot be put back, the user is told.
        var late = rules(on("A", gone), on("B", gone), settings: s)
        late.tries = ["A": 1, "B": 2]
        #expect(late.finishingRestore().byHand == ["B"])
    }
}
