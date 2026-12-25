import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var dockPlacement: DockPlacement = .auto
    public var skyMode: SkyMode = .auto
    public var paused: Bool = false
    public var launchAtLogin: Bool = false
    public var screens: [String: ScreenContent] = [:]
    /// The only record of the wallpapers the user had, by display; never lose it.
    public var originalWallpapers: [String: URL] = [:]
    /// How those are shown, where macOS says.
    public var originalWallpaperLooks: [String: WallpaperLook] = [:]
    public var onboardingShown: Bool = false
    public var wallpaperSync: Bool = true
    /// The wallpaper is never touched before the user has been asked.
    public var wallpaperAnswered: Bool = false
    /// Displays that are to get their original wallpaper back, connected or not.
    public var pendingWallpaperRestores: [String] = []
    /// Displays that kept their wallpaper when that of another one was changed.
    public var unreachedDisplays: [String] = []
    /// What every display was like when it was last connected: a change can reach those that are not, too.
    public var seenDisplays: [String: SeenDisplay] = [:]

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case dockPlacement, skyMode, paused, launchAtLogin, screens
        case originalWallpapers, originalWallpaperLooks, onboardingShown, wallpaperSync
        case wallpaperAnswered, pendingWallpaperRestores, unreachedDisplays, seenDisplays
    }

    /// Every key is optional so adding a setting later never wipes existing ones.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dockPlacement = try c.decodeIfPresent(DockPlacement.self, forKey: .dockPlacement) ?? .auto
        skyMode = try c.decodeIfPresent(SkyMode.self, forKey: .skyMode) ?? .auto
        paused = try c.decodeIfPresent(Bool.self, forKey: .paused) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        screens = try c.decodeIfPresent([String: ScreenContent].self, forKey: .screens) ?? [:]
        originalWallpapers = try c.decodeIfPresent([String: URL].self, forKey: .originalWallpapers) ?? [:]
        originalWallpaperLooks = try c.decodeIfPresent([String: WallpaperLook].self, forKey: .originalWallpaperLooks) ?? [:]
        onboardingShown = try c.decodeIfPresent(Bool.self, forKey: .onboardingShown) ?? false
        wallpaperSync = try c.decodeIfPresent(Bool.self, forKey: .wallpaperSync) ?? true
        wallpaperAnswered = try c.decodeIfPresent(Bool.self, forKey: .wallpaperAnswered) ?? false
        pendingWallpaperRestores = try c.decodeIfPresent([String].self, forKey: .pendingWallpaperRestores) ?? []
        unreachedDisplays = try c.decodeIfPresent([String].self, forKey: .unreachedDisplays) ?? []
        seenDisplays = try c.decodeIfPresent([String: SeenDisplay].self, forKey: .seenDisplays) ?? [:]
    }
}

/// One of the two save files.
public enum SaveFile: String, Equatable, Sendable {
    case game = "state"
    case settings
}

/// Something the user should hear about: what the app goes on with is not what was saved.
public enum SaveTrouble: Equatable, Sendable {
    /// It made no sense, so the app starts from scratch. The file was kept under `backupName`, in the same folder.
    case setAside(SaveFile, backupName: String)
    /// It is there but could not be read. Changes to that file are not saved until the app is started again.
    case unreadable(SaveFile)
}

extension SaveTrouble {
    /// What to tell the user about `troubles`, nil when there is nothing to tell. `backup` is the file to show.
    public static func message(_ troubles: [SaveTrouble], in language: Language = L10n.language)
        -> (title: String, text: String, backup: String?)? {
        guard !troubles.isEmpty else { return nil }
        var parts: [String] = [], backup: String?
        for trouble in troubles {
            switch trouble {
            case .setAside(let file, let name):
                parts.append(L10n.t(file == .game ? .saveSetAsideGame : .saveSetAsideSettings, name, in: language))
                backup = backup ?? name
            case .unreadable(let file):
                let text = L10n.t(file == .game ? .saveUnreadableGame : .saveUnreadableSettings, in: language)
                if !parts.contains(text) { parts.append(text) }
            }
        }
        return (L10n.t(.saveTroubleTitle, in: language), parts.joined(separator: "\n\n"), backup)
    }
}

/// Reads and writes `state.json` and `settings.json`. A file that exists but makes no sense
/// is never overwritten or dropped: it is renamed to `<name>.unreadable-<timestamp>.json` first,
/// and if that rename fails the save throws. A file that cannot even be read may be perfectly fine: it stays where
/// it is, and saving throws.
public final class SaveStore: @unchecked Sendable {
    public static let currentSchemaVersion = 1

    private let directory: URL
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    /// Why files that are there could not be loaded. What the app goes on with instead must not replace them.
    private var loadErrors: [URL: Error] = [:]
    private var found: [SaveTrouble] = []

    public init(directory: URL) {
        self.directory = directory
        self.now = { Date() }
    }

    /// Test seam: injectable clock for backup names.
    init(directory: URL, now: @escaping @Sendable () -> Date) {
        self.directory = directory
        self.now = now
    }

    /// What went wrong so far, oldest first; each only once.
    public var troubles: [SaveTrouble] {
        lock.lock(); defer { lock.unlock() }
        return found
    }

    /// Where `setAside` put a file.
    public func url(ofBackup name: String) -> URL { directory.appendingPathComponent(name) }

    private var stateURL: URL { directory.appendingPathComponent("state.json") }
    private var settingsURL: URL { directory.appendingPathComponent("settings.json") }

    // MARK: Public API

    public func loadGame() -> GameState {
        lock.lock(); defer { lock.unlock() }
        return load(stateURL, .game, readGame) ?? .fresh()
    }

    public func saveGame(_ s: GameState) throws {
        lock.lock(); defer { lock.unlock() }
        try checkLoaded(stateURL)
        _ = try readGame()   // moves an unusable existing file aside, or throws
        try write(s, to: stateURL)
    }

    public func loadSettings() -> AppSettings {
        lock.lock(); defer { lock.unlock() }
        return load(settingsURL, .settings, readSettings) ?? AppSettings()
    }

    public func saveSettings(_ s: AppSettings) throws {
        lock.lock(); defer { lock.unlock() }
        try checkLoaded(settingsURL)
        _ = try readSettings()
        try write(s, to: settingsURL)
    }

    // MARK: Reading

    private struct SchemaProbe: Decodable { var schemaVersion: Int }

    private func load<T>(_ url: URL, _ file: SaveFile, _ read: () throws -> T?) -> T? {
        do {
            return try read()
        } catch {
            loadErrors[url] = error
            note(.unreadable(file))
            return nil
        }
    }

    private func note(_ trouble: SaveTrouble) {
        if !found.contains(trouble) { found.append(trouble) }
    }

    private func checkLoaded(_ url: URL) throws {
        if let error = loadErrors[url] { throw error }
    }

    /// Nil for a missing file.
    private func contents(of url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    /// Returns nil for a missing file. Throws if the file could not be read, or is unusable and could not be moved aside.
    private func readGame() throws -> GameState? {
        guard let data = try contents(of: stateURL) else { return nil }
        if let probe = try? JSONDecoder().decode(SchemaProbe.self, from: data),
           probe.schemaVersion <= Self.currentSchemaVersion,
           var state = try? JSONDecoder().decode(GameState.self, from: data) {
            state.schemaVersion = Self.currentSchemaVersion   // which is how it is saved from now on
            return state
        }
        try moveAside(stateURL, .game)
        return nil
    }

    private func readSettings() throws -> AppSettings? {
        guard let data = try contents(of: settingsURL) else { return nil }
        if let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return settings
        }
        try moveAside(settingsURL, .settings)
        return nil
    }

    // MARK: Writing

    private func write<T: Encodable>(_ value: T, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    // MARK: Backup

    private func timestamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .current
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: now())
    }

    /// Renames `url` to a name that does not exist yet; `moveItem` never overwrites.
    private func moveAside(_ url: URL, _ file: SaveFile) throws {
        let fm = FileManager.default
        let base = "\(file.rawValue).unreadable-\(timestamp())"
        var lastError: Error?
        for n in 0..<1000 {
            let name = n == 0 ? "\(base).json" : "\(base)-\(n).json"
            let target = directory.appendingPathComponent(name)
            if fm.fileExists(atPath: target.path) { continue }
            do {
                try fm.moveItem(at: url, to: target)
                note(.setAside(file, backupName: name))
                return
            } catch {
                lastError = error
                // Another process may have taken the name; any other failure ends here.
                if fm.fileExists(atPath: target.path) { continue }
                throw error
            }
        }
        throw lastError ?? CocoaError(.fileWriteFileExists)
    }
}
