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
    _ = g.apply(DeletionBatch(items: [it, it, it], startedAt: fixedNow), calendar: cal, rng: &rng)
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
    #expect(d.launchAtLogin == true)
    #expect(d.screens.isEmpty)
    #expect(d.originalWallpapers.isEmpty)
    #expect(d.onboardingShown == false)
    #expect(d.wallpaperSync == true)
    #expect(d.wallpaperAnswered == false)
    #expect(d.pendingWallpaperRestores.isEmpty)
    #expect(d.unreachedDisplays.isEmpty)
}

/// Nobody who used an earlier version has been asked about the wallpaper yet.
@Test func olderSettingsHaveNotAnsweredForTheWallpaper() throws {
    let s = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"onboardingShown":true,"wallpaperSync":true}"#.utf8))
    #expect(!s.wallpaperAnswered && s.asksAboutWallpaper)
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

@Test func existingButUnreadableFileIsTreatedAsUndecodable() throws {
    let sb = try Sandbox(); defer { sb.cleanup() }
    try FileManager.default.createDirectory(at: sb.dir, withIntermediateDirectories: true)
    // A directory named state.json exists but cannot be read as data.
    try FileManager.default.createDirectory(at: sb.dir.appendingPathComponent("state.json"),
                                            withIntermediateDirectories: true)
    let g = store(sb).loadGame()
    #expect(g.villages.count == 1)
    #expect(sb.files(prefix: "state.unreadable-").count == 1)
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
    _ = game.apply(DeletionBatch(items: items, startedAt: fixedNow),
                   calendar: Calendar(identifier: .gregorian), rng: &rng)
    let s = store(sb)
    try s.saveGame(game.state)
    try s.saveSettings(AppSettings())
    for name in ["state.json", "settings.json"] {
        let text = String(decoding: try Data(contentsOf: sb.dir.appendingPathComponent(name)), as: UTF8.self)
        #expect(!text.contains("비밀계획"))
    }
}

@Test func settingsOnDiskFormatIsPinned() throws {
    let v1 = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    let json = """
    {"dockPlacement":"aboveDock","launchAtLogin":false,"onboardingShown":true,\
    "originalWallpapers":{"main":"file:///Users/x/a.heic"},"paused":true,"pendingWallpaperRestores":["s1"],\
    "screens":{"s1":{"village":{"_0":"11111111-1111-1111-1111-111111111111"}},"s2":{"skyOnly":{}},"s3":{"off":{}}},\
    "skyMode":{"fixed":{"_0":"night"}},"unreachedDisplays":["s2"],"wallpaperAnswered":true,"wallpaperSync":false}
    """
    let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    var expected = AppSettings()
    expected.dockPlacement = .aboveDock
    expected.launchAtLogin = false
    expected.onboardingShown = true
    expected.originalWallpapers = ["main": URL(string: "file:///Users/x/a.heic")!]
    expected.paused = true
    expected.pendingWallpaperRestores = ["s1"]
    expected.unreachedDisplays = ["s2"]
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
