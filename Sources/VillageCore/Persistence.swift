import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var dockPlacement: DockPlacement = .auto
    public var skyMode: SkyMode = .auto
    public var paused: Bool = false
    public var launchAtLogin: Bool = true
    public var screens: [String: ScreenContent] = [:]
    /// The only record of the user's original wallpaper per screen; never lose it.
    public var originalWallpapers: [String: URL] = [:]
    public var onboardingShown: Bool = false
    public var wallpaperSync: Bool = true
    /// The wallpaper is never touched before the user has been asked.
    public var wallpaperAnswered: Bool = false
    /// Screens that get their original wallpaper back once they are connected.
    public var pendingWallpaperRestores: [String] = []
    /// Screens whose wallpaper the user agreed to replace although the app cannot restore it.
    public var agreedWallpapers: [String] = []
    /// Screens whose record in `originalWallpapers` may be out of date.
    public var staleOriginals: [String] = []

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case dockPlacement, skyMode, paused, launchAtLogin, screens
        case originalWallpapers, onboardingShown, wallpaperSync
        case wallpaperAnswered, pendingWallpaperRestores, agreedWallpapers, staleOriginals
    }

    /// Every key is optional so adding a setting later never wipes existing ones.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dockPlacement = try c.decodeIfPresent(DockPlacement.self, forKey: .dockPlacement) ?? .auto
        skyMode = try c.decodeIfPresent(SkyMode.self, forKey: .skyMode) ?? .auto
        paused = try c.decodeIfPresent(Bool.self, forKey: .paused) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? true
        screens = try c.decodeIfPresent([String: ScreenContent].self, forKey: .screens) ?? [:]
        originalWallpapers = try c.decodeIfPresent([String: URL].self, forKey: .originalWallpapers) ?? [:]
        onboardingShown = try c.decodeIfPresent(Bool.self, forKey: .onboardingShown) ?? false
        wallpaperSync = try c.decodeIfPresent(Bool.self, forKey: .wallpaperSync) ?? true
        wallpaperAnswered = try c.decodeIfPresent(Bool.self, forKey: .wallpaperAnswered) ?? false
        pendingWallpaperRestores = try c.decodeIfPresent([String].self, forKey: .pendingWallpaperRestores) ?? []
        agreedWallpapers = try c.decodeIfPresent([String].self, forKey: .agreedWallpapers) ?? []
        staleOriginals = try c.decodeIfPresent([String].self, forKey: .staleOriginals) ?? []
    }
}

/// Reads and writes `state.json` and `settings.json`. A file that exists but cannot be used
/// is never overwritten or dropped: it is renamed to `<name>.unreadable-<timestamp>.json` first,
/// and if that rename fails the save throws.
public final class SaveStore: @unchecked Sendable {
    public static let currentSchemaVersion = 1

    private let directory: URL
    private let now: @Sendable () -> Date
    private let lock = NSLock()

    public init(directory: URL) {
        self.directory = directory
        self.now = { Date() }
    }

    /// Test seam: injectable clock for backup names.
    init(directory: URL, now: @escaping @Sendable () -> Date) {
        self.directory = directory
        self.now = now
    }

    private var stateURL: URL { directory.appendingPathComponent("state.json") }
    private var settingsURL: URL { directory.appendingPathComponent("settings.json") }

    // MARK: Public API

    public func loadGame() -> GameState {
        lock.lock(); defer { lock.unlock() }
        return (try? readGame()) ?? .fresh()
    }

    public func saveGame(_ s: GameState) throws {
        lock.lock(); defer { lock.unlock() }
        _ = try readGame()   // moves an unusable existing file aside, or throws
        try write(s, to: stateURL)
    }

    public func loadSettings() -> AppSettings {
        lock.lock(); defer { lock.unlock() }
        return (try? readSettings()) ?? AppSettings()
    }

    public func saveSettings(_ s: AppSettings) throws {
        lock.lock(); defer { lock.unlock() }
        _ = try readSettings()
        try write(s, to: settingsURL)
    }

    // MARK: Reading

    private struct SchemaProbe: Decodable { var schemaVersion: Int }

    /// Returns nil for a missing file. Throws only if an unusable file could not be moved aside.
    private func readGame() throws -> GameState? {
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return nil }
        if let data = try? Data(contentsOf: stateURL),
           let probe = try? JSONDecoder().decode(SchemaProbe.self, from: data),
           probe.schemaVersion <= Self.currentSchemaVersion,
           let state = try? JSONDecoder().decode(GameState.self, from: data) {
            return state
        }
        try moveAside(stateURL, stem: "state")
        return nil
    }

    private func readSettings() throws -> AppSettings? {
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return nil }
        if let data = try? Data(contentsOf: settingsURL),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return settings
        }
        try moveAside(settingsURL, stem: "settings")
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
    private func moveAside(_ url: URL, stem: String) throws {
        let fm = FileManager.default
        let base = "\(stem).unreadable-\(timestamp())"
        var lastError: Error?
        for n in 0..<1000 {
            let name = n == 0 ? "\(base).json" : "\(base)-\(n).json"
            let target = directory.appendingPathComponent(name)
            if fm.fileExists(atPath: target.path) { continue }
            do {
                try fm.moveItem(at: url, to: target)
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
