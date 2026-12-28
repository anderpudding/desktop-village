import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

/// Fresh unique directory under the system temp dir; removed on `cleanup()`.
private struct Sandbox {
    let root: URL
    var dir: URL { root.appendingPathComponent("save", isDirectory: true) }

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VillagePersistenceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func cleanup() { try? FileManager.default.removeItem(at: root) }

    func files(prefix: String) -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return all.filter { $0.lastPathComponent.hasPrefix(prefix) }.sorted { $0.path < $1.path }
    }
}

private let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)

private func store(_ sb: Sandbox, now: Date = fixedNow) -> SaveStore {
    SaveStore(directory: sb.dir, now: { now })
}

private func playedState() -> GameState {
    var g = Game(state: .fresh())
    var rng = SeededRNG(seed: 3)
    let it = DeletedItem(category: .tech, ext: "pdf", sizeBytes: 10, isDirectory: false,
                         createdAt: nil, modifiedAt: nil,
                         nameFlags: NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false),
                         identity: 1)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    _ = g.applyAndFinish(DeletionBatch(items: [it, it, it], startedAt: fixedNow), calendar: cal, rng: &rng)
    return g.state
}

@Test func roundTrip() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let s = store(sb)
    let state = playedState()
    var settings = AppSettings()
    settings.paused = true
    settings.skyMode = .fixed(.dawn)
    settings.screens = ["A": .village(state.activeVillageID), "B": .off]
    settings.originalWallpapers = ["A": URL(fileURLWithPath: "/Users/x/Pictures/a.heic")]
    settings.wallpaperSync = false
    try s.saveGame(state)
    try s.saveSettings(settings)
    let again = store(sb)
    #expect(again.loadGame() == state)
    #expect(again.loadSettings() == settings)
}

@Test func missingFilesGiveDefaultsAndNoBackup() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let s = store(sb)
    #expect(s.loadSettings() == AppSettings())
    let g = s.loadGame()
    #expect(g.villages.count == 1)
    #expect(g.schemaVersion == 1)
    #expect(!FileManager.default.fileExists(atPath: sb.dir.path))
}

@Test func settingsDefaults() {
    let d = AppSettings()
    #expect(d.dockPlacement == .auto)
    #expect(d.skyMode == .auto)
    #expect(d.paused == false)
    #expect(d.launchAtLogin == false)
    #expect(d.screens.isEmpty)
    #expect(d.originalWallpapers.isEmpty)
    #expect(d.originalWallpaperLooks.isEmpty)
    #expect(d.onboardingShown == false)
    #expect(d.wallpaperSync == true)
    #expect(d.wallpaperAnswered == false)
    #expect(d.pendingWallpaperRestores.isEmpty)
    #expect(d.unreachedDisplays.isEmpty)
    #expect(d.seenDisplays.isEmpty)
}

@Test func theLoginSettingOfAnEarlierVersionStays() throws {
    for saved in [true, false] {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"launchAtLogin":\#(saved)}"#.utf8))
        #expect(s.launchAtLogin == saved)
    }
}

/// Nobody who used an earlier version has been asked about the wallpaper yet.
@Test func olderSettingsHaveNotAnsweredForTheWallpaper() throws {
    let s = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"onboardingShown":true,"wallpaperSync":true}"#.utf8))
    #expect(!s.wallpaperAnswered && s.asksAboutWallpaper(canReadTrash: true))
}

/// An agreement to lose a wallpaper does not outlive the app.
@Test func agreementsInOlderSettingsAreIgnored() throws {
    let s = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"agreedWallpapers":["A"],"paused":true}"#.utf8))
    #expect(s.paused)
    #expect(!String(decoding: try JSONEncoder().encode(s), as: UTF8.self).contains("agreed"))
}

@Test func emptyObjectDecodesToSettingsDefaults() throws {
    let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
    #expect(s == AppSettings())
}

@Test func corruptFileIsBackedUp() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    let bytes = Data("{".utf8)
    try bytes.write(to: sb.dir.appendingPathComponent("state.json"))
    let g = store(sb).loadGame()
    #expect(g.villages.count == 1)
    let backups = sb.files(prefix: "state.unreadable-")
    #expect(backups.count == 1)
    #expect(try Data(contentsOf: backups[0]) == bytes)
    #expect(!FileManager.default.fileExists(atPath: sb.dir.appendingPathComponent("state.json").path))
}

@Test func newerSchemaIsBackedUpByteForByte() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    // Shape differs from today's GameState: must still be recognised via schemaVersion alone.
    let bytes = Data(#"{"schemaVersion":2,"world":{"cells":[1,2,3]}}"#.utf8)
    try bytes.write(to: sb.dir.appendingPathComponent("state.json"))
    let g = store(sb).loadGame()
    #expect(g.schemaVersion == 1)
    let backups = sb.files(prefix: "state.unreadable-")
    #expect(backups.count == 1)
    #expect(try Data(contentsOf: backups[0]) == bytes)
}

@Test func newerSchemaWithValidShapeIsBackedUp() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    var st = playedState()
    st.schemaVersion = 2
    let bytes = try JSONEncoder().encode(st)
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    try bytes.write(to: sb.dir.appendingPathComponent("state.json"))
    let g = store(sb).loadGame()
    #expect(g.schemaVersion == 1)
    #expect(try Data(contentsOf: sb.files(prefix: "state.unreadable-")[0]) == bytes)
}

/// Otherwise an older app could not tell that it must leave the save alone.
@Test func anOlderSaveIsSavedWithTodaysSchemaVersion() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    var old = playedState()
    old.schemaVersion = 0
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    try JSONEncoder().encode(old).write(to: sb.dir.appendingPathComponent("state.json"))
    let loaded = store(sb).loadGame()
    #expect(loaded.schemaVersion == SaveStore.currentSchemaVersion)
    #expect(loaded.villages == old.villages)
    #expect(GameState.fresh().schemaVersion == SaveStore.currentSchemaVersion)
}

@Test func unreadableSettingsAreBackedUp() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    let bytes = Data("not json".utf8)
    try bytes.write(to: sb.dir.appendingPathComponent("settings.json"))
    #expect(store(sb).loadSettings() == AppSettings())
    let backups = sb.files(prefix: "settings.unreadable-")
    #expect(backups.count == 1)
    #expect(try Data(contentsOf: backups[0]) == bytes)
}

/// Failing to read a file does not say that anything is wrong with it.
@Test(arguments: ["state", "settings"])
func aFileThatCannotBeReadStaysAsItIs(name: String) throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    var state = playedState()
    state.expeditionWaiting = true
    var settings = AppSettings()
    settings.paused = true
    try store(sb).saveGame(state)
    try store(sb).saveSettings(settings)
    let file = sb.dir.appendingPathComponent("\(name).json")
    let bytes = try Data(contentsOf: file)
    func allowReading(_ yes: Bool) throws {
        try FileManager.default.setAttributes([.posixPermissions: yes ? 0o644 : 0], ofItemAtPath: file.path)
    }
    func save(_ s: SaveStore) throws {
        if name == "state" { try s.saveGame(.fresh()) } else { try s.saveSettings(AppSettings()) }
    }

    try allowReading(false)
    let s = store(sb)
    #expect(s.loadGame().expeditionWaiting == (name != "state"))
    #expect(s.loadSettings().paused == (name != "settings"))
    #expect(throws: (any Error).self) { try save(s) }
    // It can be read again, but what would be saved does not build on it.
    try allowReading(true)
    #expect(throws: (any Error).self) { try save(s) }
    #expect(try Data(contentsOf: file) == bytes)
    #expect(sb.files(prefix: "\(name).unreadable-").isEmpty)

    let next = store(sb)
    #expect(next.loadGame() == state && next.loadSettings() == settings)
    try save(next)
}

/// Read without trouble once, so there is nothing to lose by trying again.
@Test func aPassingReadErrorOnlyDelaysSaving() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let s = store(sb)
    try s.saveGame(playedState())
    let file = sb.dir.appendingPathComponent("state.json")
    var new = s.loadGame()
    new.expeditionWaiting = true
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
    #expect(throws: (any Error).self) { try s.saveGame(new) }
    try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
    try s.saveGame(new)
    #expect(store(sb).loadGame() == new)
}

@Test func twoBackupsInSameSecondDoNotCollide() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    let s = store(sb)
    try Data("{a".utf8).write(to: sb.dir.appendingPathComponent("state.json"))
    _ = s.loadGame()
    try Data("{b".utf8).write(to: sb.dir.appendingPathComponent("state.json"))
    _ = s.loadGame()
    let backups = sb.files(prefix: "state.unreadable-")
    #expect(backups.count == 2)
    let contents = Set(try backups.map { String(decoding: try Data(contentsOf: $0), as: UTF8.self) })
    #expect(contents == ["{a", "{b"])
}

@Test func backupNameUsesGregorianYearRegardlessOfLocale() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    try Data("{".utf8).write(to: sb.dir.appendingPathComponent("state.json"))
    _ = store(sb).loadGame()
    let name = sb.files(prefix: "state.unreadable-")[0].lastPathComponent
    let year = Calendar(identifier: .gregorian).component(.year, from: fixedNow)
    #expect(name.hasPrefix("state.unreadable-\(year)"))
    let stamp = name.dropFirst("state.unreadable-".count).dropLast(".json".count)
    #expect(stamp.count == 15)
    #expect(stamp.dropFirst(8).first == "-")
    #expect(stamp.allSatisfy { $0.isASCII && ($0.isNumber || $0 == "-") })
}

@Test func saveThrowsRatherThanOverwriteWhenBackupFails() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    let original = Data("{".utf8)
    let path = sb.dir.appendingPathComponent("state.json")
    try original.write(to: path)
    // Make the directory read-only so the rename fails.
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: sb.dir.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: sb.dir.path) }
    let s = store(sb)
    _ = s.loadGame()
    #expect(throws: (any Error).self) { try s.saveGame(.fresh()) }
    #expect(try Data(contentsOf: path) == original)
}

@Test func settingsSaveThrowsRatherThanOverwriteWhenBackupFails() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    let original = Data("junk".utf8)
    let path = sb.dir.appendingPathComponent("settings.json")
    try original.write(to: path)
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: sb.dir.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: sb.dir.path) }
    let s = store(sb)
    #expect(s.loadSettings() == AppSettings())
    #expect(throws: (any Error).self) { try s.saveSettings(AppSettings()) }
    #expect(try Data(contentsOf: path) == original)
}

@Test func savingCreatesMissingDirectoryAndOverwritesValidFile() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let s = store(sb)
    try s.saveGame(.fresh())
    var second = GameState.fresh()
    second.expeditionWaiting = true
    try s.saveGame(second)
    #expect(s.loadGame() == second)
    #expect(sb.files(prefix: "state.unreadable-").isEmpty)
}

@Test func noFileNamesPersisted() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let files = sb.root.appendingPathComponent("files", isDirectory: true)
    try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
    let secret = files.appendingPathComponent("비밀계획_최종.pdf")
    try Data("x".utf8).write(to: secret)
    let items = TrashScanner.readItems(at: secret)
    #expect(items.count == 1)
    var game = Game(state: .fresh())
    var rng = SeededRNG(seed: 5)
    _ = game.apply(DeletionBatch(items: items, startedAt: fixedNow), now: fixedNow,
                   calendar: Calendar(identifier: .gregorian), rng: &rng)
    #expect(game.state.villages[0].studies.count == 1)   // saved while it is under way
    let s = store(sb)
    try s.saveGame(game.state)
    try s.saveSettings(AppSettings())
    for name in ["state.json", "settings.json"] {
        let text = String(decoding: try Data(contentsOf: sb.dir.appendingPathComponent(name)), as: UTF8.self)
        #expect(!text.contains("비밀계획"))
    }
    let saved = String(decoding: try Data(contentsOf: sb.dir.appendingPathComponent("state.json")), as: UTF8.self)
    #expect(saved.contains("studies"))
    for key in ["sizeBytes", "createdAt", "modifiedAt", "identity"] { #expect(!saved.contains(key)) }
}

@Test func settingsOnDiskFormatIsPinned() throws {
    let v1 = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    let json = """
    {"dockPlacement":"aboveDock","launchAtLogin":false,"onboardingShown":true,\
    "originalWallpaperLooks":{"main":{"clips":false,"fill":[0,0.5,1,1],"scaling":3}},\
    "originalWallpapers":{"main":"file:///Users/x/a.heic"},"paused":true,"pendingWallpaperRestores":["s1"],\
    "screens":{"s1":{"village":{"_0":"11111111-1111-1111-1111-111111111111"}},"s2":{"skyOnly":{}},"s3":{"off":{}}},\
    "seenDisplays":{"s2":{"isShown":true,"mayBeCovered":false,"name":"LG","wallpaper":"file:///Users/x/b.heic"}},\
    "skyMode":{"fixed":{"_0":"night"}},"unreachedDisplays":["s2"],"wallpaperAnswered":true,"wallpaperSync":false}
    """
    let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    var expected = AppSettings()
    expected.dockPlacement = .aboveDock
    expected.launchAtLogin = false
    expected.onboardingShown = true
    expected.originalWallpapers = ["main": URL(string: "file:///Users/x/a.heic")!]
    expected.originalWallpaperLooks = ["main": WallpaperLook(scaling: 3, clips: false, fill: [0, 0.5, 1, 1])]
    expected.paused = true
    expected.pendingWallpaperRestores = ["s1"]
    expected.unreachedDisplays = ["s2"]
    expected.seenDisplays = ["s2": SeenDisplay(name: "LG", wallpaper: URL(string: "file:///Users/x/b.heic")!, isShown: true)]
    expected.wallpaperAnswered = true
    expected.screens = ["s1": .village(v1), "s2": .skyOnly, "s3": .off]
    expected.skyMode = .fixed(.night)
    expected.wallpaperSync = false
    #expect(decoded == expected)

    // Encoding with sorted keys reproduces the same bytes.
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    #expect(String(decoding: try enc.encode(expected), as: UTF8.self) == json)
}

// MARK: Telling the user

@Test(arguments: [SaveFile.game, .settings])
func anUnreadableFileOnlyDisablesAndWarnsAboutItsOwnSaving(file: SaveFile) throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try store(sb).saveGame(playedState())
    try store(sb).saveSettings(AppSettings())
    let path = sb.dir.appendingPathComponent("\(file.rawValue).json")
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: path.path) }

    let s = store(sb)
    var game = s.loadGame()
    var settings = s.loadSettings()
    game.expeditionWaiting.toggle()
    settings.paused.toggle()
    #expect(s.troubles == [.unreadable(file)])
    let english = try #require(SaveTrouble.message(s.troubles, in: .en)).text
    let korean = try #require(SaveTrouble.message(s.troubles, in: .ko)).text
    if file == .game {
        #expect(english.contains("village") && !english.contains("settings"))
        #expect(korean.contains("마을") && !korean.contains("설정"))
        #expect(throws: (any Error).self) { try s.saveGame(game) }
        try s.saveSettings(settings)
        #expect(store(sb).loadSettings() == settings)
    } else {
        #expect(english.contains("settings") && !english.contains("village"))
        #expect(korean.contains("설정") && !korean.contains("마을"))
        #expect(throws: (any Error).self) { try s.saveSettings(settings) }
        try s.saveGame(game)
        #expect(store(sb).loadGame() == game)
    }
}

@Test func nothingToTellAfterAGoodOrMissingSave() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    let first = store(sb)
    _ = first.loadGame(); _ = first.loadSettings()
    #expect(first.troubles.isEmpty)
    try first.saveGame(playedState())
    try first.saveSettings(AppSettings())
    let second = store(sb)
    _ = second.loadGame(); _ = second.loadSettings()
    #expect(second.troubles.isEmpty)
    #expect(SaveTrouble.message(second.troubles) == nil)
}

@Test func aSetAsideFileIsToldWithItsBackupName() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    try Data("{".utf8).write(to: sb.dir.appendingPathComponent("state.json"))
    try Data("no".utf8).write(to: sb.dir.appendingPathComponent("settings.json"))
    let s = store(sb)
    _ = s.loadGame(); _ = s.loadSettings()
    let game = sb.files(prefix: "state.unreadable-")[0].lastPathComponent
    let settings = sb.files(prefix: "settings.unreadable-")[0].lastPathComponent
    #expect(s.troubles == [.setAside(.game, backupName: game), .setAside(.settings, backupName: settings)])
    #expect(s.url(ofBackup: game).resolvingSymlinksInPath().path == sb.files(prefix: "state.unreadable-")[0].resolvingSymlinksInPath().path)

    let message = try #require(SaveTrouble.message(s.troubles, in: .en))
    #expect(message.backup == game)
    #expect(message.text.contains(game) && message.text.contains(settings))
    #expect(message.text.contains("new one has begun") && message.text.contains("defaults"))
    #expect(try #require(SaveTrouble.message(s.troubles, in: .ko)).text.contains("새로 시작"))
}

@Test func eachFileThatCannotBeReadIsToldOnce() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try store(sb).saveGame(playedState())
    try store(sb).saveSettings(AppSettings())
    for name in ["state", "settings"] {
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: sb.dir.appendingPathComponent("\(name).json").path)
    }
    defer {
        for name in ["state", "settings"] {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: sb.dir.appendingPathComponent("\(name).json").path)
        }
    }
    let s = store(sb)
    _ = s.loadGame(); _ = s.loadGame(); _ = s.loadSettings()
    #expect(s.troubles == [.unreadable(.game), .unreadable(.settings)])
    let message = try #require(SaveTrouble.message(s.troubles, in: .en))
    #expect(message.backup == nil)
    #expect(message.text.components(separatedBy: "\n\n").count == 2)
    #expect(message.text.contains(L10n.t(.saveUnreadableGame, in: .en)))
    #expect(message.text.contains(L10n.t(.saveUnreadableSettings, in: .en)))
}

/// The largest count used to stop the app at the next file of that day.
@Test(arguments: [Int.max, -5]) func aDamagedDailyCountStillCounts(count: Int) {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    var counter = DailyCounter(day: "2027-01-15", count: count)   // the day of `fixedNow`
    #expect(counter.next(at: fixedNow, calendar: utc) == (count < 0 ? 1 : .max))
    #expect(counter.next(at: fixedNow.addingTimeInterval(86_400), calendar: utc) == 1)
}

@Test(arguments: ["1e300", "9223372036854775808", "\"many\"", "null"])
func anUnreadableDailyCountCostsOnlyTheCount(count: String) throws {
    var state = playedState()
    state.daily = DailyCounter(day: "2027-01-15", count: 77)
    let json = String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
    #expect(json.contains("\"count\":77"))
    let damaged = json.replacingOccurrences(of: "\"count\":77", with: "\"count\":\(count)")
    let read = try JSONDecoder().decode(GameState.self, from: Data(damaged.utf8))
    #expect(read.daily == DailyCounter())
    #expect(read.villages == state.villages && read.foundRelics == state.foundRelics)
}
