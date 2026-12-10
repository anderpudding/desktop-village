#if DEBUG
import AppKit
import SwiftUI
import VillageCore

/// Debug builds only: `DV_UI_SNAPSHOT=<prefix>` writes pictures of the windows and the text of the menu, off screen,
/// then quits. For the other language add `-AppleLanguages "(en)"`. Nothing is saved or watched.
@MainActor
enum UISnapshots {
    static func write(to prefix: String) {
        NSApp.finishLaunching()
        for dark in [false, true] {
            let suffix = "\(L10n.language)-\(dark ? "dark" : "light").png"
            let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for watching in [true, false] {
                let (windows, wallpaper) = makeWindows(midGame, watching: watching)
                save(windows.make(.guide), appearance, "\(prefix)guide-\(watching ? "allowed" : "asking")-\(suffix)")
                if watching {
                    for restorable in [true, false] {
                        let kind = restorable ? "restorable" : "byhand"
                        let guide = windows.make(.guide), question = windows.make(.wallpaper)
                        wallpaper.pretend(isRestorable: restorable)
                        if !restorable { save(guide, appearance, "\(prefix)guide-allowed-byhand-\(suffix)") }
                        save(question, appearance, "\(prefix)wallpaper-\(kind)-\(suffix)")
                    }
                    var matching = AppSettings()
                    matching.answerWallpaper(sync: true)
                    matching.originalWallpapers = ["A": URL(fileURLWithPath: "/a.jpg")]
                    save(makeWindows(midGame, watching: true, settings: matching).0.make(.settings), appearance,
                         "\(prefix)settings-\(suffix)", height: 1060)
                    var paused = AppSettings()
                    paused.paused = true
                    let (others, unasked) = makeWindows(midGame, watching: true, settings: paused)
                    let settings = others.make(.settings)
                    unasked.pretend(isRestorable: false)
                    save(settings, appearance, "\(prefix)settings-byhand-paused-\(suffix)", height: 1060)
                    save(windows.make(.relicBook), appearance, "\(prefix)relics-\(suffix)", height: 1900)
                }
            }
            let everything = makeWindows(game(points: [:], relics: Set(RelicCatalog.all.map(\.id))), watching: true).0
            save(everything.make(.relicBook), appearance, "\(prefix)relics-all-\(suffix)", height: 1900)
            let block = NSHostingView(rootView: StatusBlock(status: VillageStatus(midGame), note: nil))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: block.fittingSize), styleMask: .titled,
                                  backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            block.frame.size = block.fittingSize
            window.contentView!.addSubview(block)
            save(window, appearance, "\(prefix)menu-\(suffix)")
        }

        var paused = AppSettings()
        paused.paused = true
        for state in [GameState.fresh(), midGame, waiting] {
            let view = NSHostingView(rootView: StatusBlock(status: VillageStatus(state), note: nil))
            print("menu block", view.fittingSize)
        }
        dump("fresh village", .fresh(), watching: true)
        dump("mid-game, two relics found since the book was opened", midGame, watching: true, newRelics: 2)
        dump("observer mode", midGame, watching: false)
        dump("paused", midGame, watching: true, settings: paused)
        dump("expedition waiting", waiting, watching: true)
        checkGuide()
        checkGuideSize()
        checkSaving()
    }

    private static let midGame = game(
        points: [.art: 74.6, .history: 31, .music: 12.3, .tech: 0.3],
        relics: ["empty_box", "paper_boat", "monday_mug", "ancient_scroll", "giants_burden", "endless_manuscript",
                 "great_cleanup", "new_year_bell"])
    private static let waiting = game(points: [.art: 1200, .tech: 700, .trade: 12], relics: [], waiting: true)

    private static func game(points: [Category: Double], relics: Set<String>, waiting: Bool = false) -> GameState {
        let village = Village(region: .meadow, points: points)
        return GameState(villages: [village], activeVillageID: village.id, foundRelics: relics, expeditionWaiting: waiting)
    }

    private static func makeWindows(_ state: GameState, watching: Bool,
                                    settings: AppSettings = AppSettings()) -> (AppWindows, WallpaperManager) {
        let game = GameController(store: nil, state: state, settings: settings)
        game.pretend(watching: watching)
        let wallpaper = wallpaper(game)
        let windows = AppWindows(game: game, login: LoginItem(live: false, isOn: true), wallpaper: wallpaper, art: PlaceholderArt())
        windows.pretend(newRelics: ["monday_mug", "new_year_bell"])
        return (windows, wallpaper)
    }

    /// Never changes a wallpaper and never writes a picture.
    private static func wallpaper(_ game: GameController) -> WallpaperManager {
        WallpaperManager(game: game, development: DevelopmentRun(environment: ["DV_DATA_DIR": ""]),
                         usualFolder: URL(fileURLWithPath: "/nowhere"), standInFolder: nil)
    }

    private static func dump(_ title: String, _ state: GameState, watching: Bool, settings: AppSettings = AppSettings(),
                             newRelics: Int = 0) {
        let game = GameController(store: nil, state: state, settings: settings)
        game.pretend(watching: watching)
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: PlaceholderArt())
        if newRelics > 0 { windows.pretend(newRelics: Set(state.foundRelics.prefix(newRelics))) }
        print("== \(title) (\(L10n.language))")
        for item in StatusMenu(game: game, windows: windows).menu.items {
            guard !item.isSeparatorItem else { print("  ----"); continue }
            let text = item.title.split(separator: "\n").joined(separator: "\n    ")
            let badge = item.badge?.stringValue.map { "  [\($0)]" } ?? ""
            let key = item.keyEquivalent.isEmpty ? "" : "  (Command-\(item.keyEquivalent.uppercased()))"
            print("  \(text)\(badge)\(key)\(item.isEnabled ? "" : "  - disabled")")
        }
    }

    /// Closing the guide the first time counts; seeing it again changes nothing.
    private static func checkGuide() {
        for wanted in [true, false] {
            var settings = AppSettings()
            settings.launchAtLogin = wanted
            let game = GameController(store: nil, state: .fresh(), settings: settings)
            let login = LoginItem(live: false, isOn: !wanted)
            let windows = AppWindows(game: game, login: login, wallpaper: wallpaper(game), art: PlaceholderArt())
            let window = windows.pretendOpen(.guide)
            let before = (game.settings.onboardingShown, login.isOn)
            window.close()
            let after = (game.settings.onboardingShown, login.isOn)
            login.set(!wanted)
            windows.pretendOpen(.guide).close()
            print("guide closed, start at login \(wanted): \(before) -> \(after), again -> \(login.isOn)")
        }
    }

    /// What the windows change reaches the save, and the entries of screens that are not connected survive.
    private static func checkSaving() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("DVUICheck-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = SaveStore(directory: folder)
        var settings = AppSettings()
        settings.screens["GONE"] = .skyOnly
        let game = GameController(store: store, state: .fresh(), settings: settings)
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: PlaceholderArt())
        windows.pretendOpen(.guide).close()
        game.settings.dockPlacement = .screenBottom
        game.settings.skyMode = .fixed(.night)
        game.settings.screens["HERE"] = .off
        game.settings.paused = true
        game.settings.wallpaperSync = false
        game.shutdown()
        let saved = store.loadSettings()
        print("saved settings as set: \(saved == game.settings), guide shown: \(saved.onboardingShown), screens: \(saved.screens)")
    }

    /// The guide's window follows its contents, keeping its title bar in place.
    private static func checkGuideSize() {
        let game = GameController(store: nil, state: .fresh(), settings: AppSettings())
        let window = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: PlaceholderArt()).make(.guide)
        for watching in [false, true, false] {
            game.pretend(watching: watching)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4))
            window.layoutIfNeeded()
            print("guide window, allowed \(watching): height \(window.frame.height), top at \(window.frame.maxY)")
        }
    }

    private static func save(_ window: NSWindow, _ appearance: NSAppearance?, _ path: String, height: CGFloat? = nil) {
        if let height { window.setContentSize(NSSize(width: window.contentView!.frame.width, height: height)) }
        window.appearance = appearance
        for _ in 0..<3 {
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
        }
        guard let view = window.contentView?.superview,
              let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return print("no picture: \(path)") }
        view.cacheDisplay(in: view.bounds, to: image)
        do {
            try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            print("wrote \(path) \(Int(view.bounds.width))x\(Int(view.bounds.height))")
        } catch { print("cannot write \(path)") }
    }
}
#endif
