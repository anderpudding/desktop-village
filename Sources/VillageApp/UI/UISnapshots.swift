#if DEBUG
import AppKit
import SwiftUI
import VillageCore

/// Debug builds only: `DV_UI_SNAPSHOT=<prefix>` writes pictures of the windows and the text of the menu, off screen,
/// in both languages. Nothing is saved or watched.
@MainActor
enum UISnapshots {
    private static let displays = ["Studio Display", "Built-in Retina Display", "Monitor"].map {
        WallpaperManager.Named(key: $0, name: $0)
    }
    private static let noUpdates = Updater(feed: nil)
    /// Never started.
    private static let updates = Updater(feed: UpdateFeed(feed: "https://example.com/appcast.xml",
                                                          key: Data(count: 32).base64EncodedString()))

    static func write(to prefix: String) {
        NSApp.finishLaunching()
        for language in [Language.en, .ko] {
            L10n.language = language
            writeWindows(to: prefix)
            dumpMenus()
        }
        checkGuide()
        checkGuideSize()
        checkSaving()
        checkFirstClick()
        checkBook()
    }

    private static func writeWindows(to prefix: String) {
        for dark in [false, true] {
            let suffix = "\(L10n.language)-\(dark ? "dark" : "light").png"
            let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for watching in [true, false] {
                let (windows, wallpaper) = makeWindows(midGame, watching: watching)
                save(windows.make(.guide), appearance, "\(prefix)guide-\(watching ? "allowed" : "asking")-\(suffix)")
                if watching {
                    let updating = makeWindows(midGame, watching: true, updater: updates).0
                    save(updating.make(.guide), appearance, "\(prefix)guide-updates-\(suffix)")
                    for restorable in [true, false] {
                        let question = windows.make(.wallpaper)
                        wallpaper.pretend(notRestorable: restorable ? [] : displays)
                        save(question, appearance, "\(prefix)wallpaper-\(restorable ? "restorable" : "byhand")-\(suffix)")
                    }
                    var matching = AppSettings()
                    matching.answerWallpaper(sync: true)
                    let (all, matched) = makeWindows(midGame, watching: true, settings: matching)
                    let settings = all.make(.settings)
                    matched.pretend(canRestore: true)
                    save(settings, appearance, "\(prefix)settings-\(suffix)", height: 1120)
                    let stopped = all.make(.settings)
                    matched.pretend(notRestorable: displays, stoppedBy: Array(displays.prefix(2)),
                                    unreadable: Array(displays.suffix(1)), canRestore: true)
                    save(stopped, appearance, "\(prefix)settings-stopped-\(suffix)", height: 1180)
                    let restore = NSWindow(contentViewController: NSHostingController(rootView: WallpaperQuestionView(
                        wallpaper: wallpaper, question: .restore) { _ in }))
                    wallpaper.pretend(notRestorable: Array(displays.suffix(1)))
                    restore.title = L10n.t(.appName)
                    restore.isReleasedWhenClosed = false
                    restore.styleMask = [.titled, .closable]
                    save(restore, appearance, "\(prefix)wallpaper-restore-\(suffix)")
                    var paused = AppSettings()
                    paused.paused = true
                    paused.onboardingShown = true
                    let (others, unasked) = makeWindows(midGame, watching: true, settings: paused)
                    let off = others.make(.settings)
                    unasked.pretend(notRestorable: displays)
                    save(off, appearance, "\(prefix)settings-byhand-paused-\(suffix)", height: 1120)
                    save(others.make(.guide), appearance, "\(prefix)guide-paused-\(suffix)")
                    save(windows.make(.relicBook), appearance, "\(prefix)relics-\(suffix)")
                }
            }
            let everything = makeWindows(game(points: [:], relics: Set(RelicCatalog.all.map(\.id))), watching: true).0
            save(everything.make(.relicBook), appearance, "\(prefix)relics-all-\(suffix)")
            save(makeWindows(.fresh(), watching: true).0.make(.relicBook), appearance, "\(prefix)relics-none-\(suffix)")
            writeBooks(to: prefix, appearance, suffix)
            for (name, state, note) in [("menu", midGame, nil), ("menu-studying", studying, nil),
                                        ("menu-paused", midGame, L10n.t(.pausedNote))] as [(String, GameState, String?)] {
                let block = NSHostingView(rootView: StatusBlock(status: VillageStatus(state), note: note))
                save(bare(block, size: block.fittingSize), appearance, "\(prefix)\(name)-\(suffix)")
            }
            let move = AppDelegate.makeMoveAlert()
            move.layout()
            save(move.window, appearance, "\(prefix)move-\(suffix)")
            let troubles: [SaveTrouble] = [.setAside(.game, backupName: "state.unreadable-20261221-091500.json"),
                                           .unreadable(.settings)]
            let saveAlert = AppDelegate.makeSaveAlert(SaveTrouble.message(troubles)!)
            saveAlert.layout()
            save(saveAlert.window, appearance, "\(prefix)save-trouble-\(suffix)")
        }
    }

    /// The book at its smallest, with a relic that has not been found, and a page with a text as long as a story.
    private static func writeBooks(to prefix: String, _ appearance: NSAppearance?, _ suffix: String) {
        let game = GameController(store: nil, state: midGame, settings: AppSettings())
        let unknown = RelicBookView(game: game, art: AtlasArt(), seen: midGame.foundRelics, selection: RelicIndex.relics.count - 1)
        save(bare(NSHostingView(rootView: unknown), size: NSSize(width: 800, height: 620)), appearance,
             "\(prefix)relics-unknown-smallest-\(suffix)")
        let all = GameController(store: nil, state: Self.game(points: [:], relics: Set(RelicCatalog.all.map(\.id))), settings: AppSettings())
        for id in ["friday_13th_phantom", "dragons_hoard"] {
            let index = RelicIndex.relics.firstIndex { $0.id == id } ?? 0
            for (name, size) in [("story", NSSize(width: 900, height: 660)), ("story-smallest", NSSize(width: 800, height: 620))] {
                let book = RelicBookView(game: all, art: AtlasArt(), seen: all.state.foundRelics, selection: index)
                save(bare(NSHostingView(rootView: book), size: size), appearance, "\(prefix)relics-\(name)-\(id)-\(suffix)")
            }
        }
        let relic = RelicCatalog.relic(id: "friday_13th_phantom")!
        let long = Relic(id: relic.id, grade: relic.grade, chance: 0, nameKo: relic.nameKo, nameEn: relic.nameEn,
                         descKo: Array(repeating: relic.descKo, count: 5).joined(separator: " "),
                         descEn: Array(repeating: relic.descEn, count: 5).joined(separator: " "), condition: { _ in false })
        let sprite = AtlasArt().image(for: .relic(id: relic.id), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
        let page = RelicPage(entry: RelicEntry(long, found: [long.id], seen: []), sprite: sprite, number: 30).villageFrame("page")
        save(bare(NSHostingView(rootView: page), size: NSSize(width: 480, height: 578)), appearance, "\(prefix)relics-long-\(suffix)")
    }

    private static func bare(_ view: NSView, size: NSSize) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view.frame.size = size
        window.contentView!.addSubview(view)
        return window
    }

    private static func dumpMenus() {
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
        dump("two studies under way", studying, watching: true)
        let found = Updater(feed: nil)
        found.pretend(waitingVersion: "1.2.0")
        dump("a new version found", midGame, watching: true, updater: found)
    }

    /// What a click does while another app is in front. The windows cannot be seen.
    private static func checkFirstClick() {
        let game = GameController(store: nil, state: .fresh(), settings: AppSettings())
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: AtlasArt(), updater: noUpdates)
        let guide = windows.make(.guide)
        guide.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
        let box = buttons(in: guide.contentView).first { $0.title == L10n.t(.guideLaunchAtLogin) }
        let before = game.settings.launchAtLogin
        if let box { click(box, in: guide) }
        print("first click, app active \(NSApp.isActive): login \(before) -> \(game.settings.launchAtLogin)")

        for guarded in [false, true] {
            var answers = 0, forward = 0
            let content = NSHostingController(rootView: WallpaperQuestionView(wallpaper: wallpaper(game), question: .match) { _ in answers += 1 })
            let window = guarded ? ProbeWindow(contentViewController: content) : NSWindow(contentViewController: content)
            (window as? ProbeWindow)?.onForward = { forward += 1 }
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
            let all = buttons(in: window.contentView)
            for button in all { click(button, in: window) }
            print("wallpaper question, guarded \(guarded): \(all.count) buttons clicked, \(answers) answers, \(forward) blocked")
        }
    }

    /// Arrow keys and clicks turn to another relic.
    private static func checkBook() {
        let game = GameController(store: nil, state: midGame, settings: AppSettings())
        let book = RelicBookView(game: game, art: AtlasArt(), seen: midGame.foundRelics.subtracting(["monday_mug", "new_year_bell"]))
        let window = bare(NSView(), size: NSSize(width: 900, height: 660))
        window.contentView = FirstMouseView(rootView: book)
        window.alphaValue = 0
        window.ignoresMouseEvents = true   // the user's own
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        func page() -> Data? {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            guard let view = window.contentView else { return nil }
            let right = NSRect(x: 400, y: 0, width: 440, height: view.bounds.height)
            guard let image = view.bitmapImageRepForCachingDisplay(in: right) else { return nil }
            view.cacheDisplay(in: right, to: image)
            return image.tiffRepresentation
        }
        func press(_ code: UInt16, _ character: Int) {
            let text = String(UnicodeScalar(character)!)
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                window.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [.function, .numericPad], timestamp: 0,
                                                  windowNumber: window.windowNumber, context: nil, characters: text,
                                                  charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!)
            }
        }
        let first = page()
        press(125, NSDownArrowFunctionKey)
        let second = page()
        press(126, NSUpArrowFunctionKey)
        let back = page()
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {   // on the box, the first relic
            window.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: 72, y: window.contentView!.bounds.height - 188),
                                                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        let clicked = page()
        print("relic book: down turns the page \(first != second), up turns it back \(first == back), a click turns it \(clicked != back)")
    }

    /// Takes clicks although the app is not in front.
    private final class FirstMouseView<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private final class ProbeWindow: QuestionWindow {
        var onForward: (() -> Void)?
        override func bringForward() { onForward?() }
    }

    private static func buttons(in view: NSView?) -> [NSButton] {
        guard let view else { return [] }
        return ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap { buttons(in: $0) }
    }

    private static func click(_ view: NSView, in window: NSWindow) {
        window.alphaValue = 0
        window.ignoresMouseEvents = true   // the user's own
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        let point = view.convert(NSPoint(x: min(10, view.bounds.midX), y: view.bounds.midY), to: nil)
        let events = [NSEvent.EventType.leftMouseDown, .leftMouseUp].compactMap {
            NSEvent.mouseEvent(with: $0, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                               windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
        }
        NSApp.postEvent(events[1], atStart: false)
        window.sendEvent(events[0])
        // Whatever did not track the mouse leaves the button going up behind.
        while let left = NSApp.nextEvent(matching: .leftMouseUp, until: Date(timeIntervalSinceNow: 0.1), inMode: .default, dequeue: true) {
            window.sendEvent(left)
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }

    private static let escape = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
        characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!

    private static let midGame = game(
        points: [.art: 74.6, .history: 31, .music: 12.3, .tech: 0.3],
        relics: ["empty_box", "paper_boat", "monday_mug", "ancient_scroll", "giants_burden", "endless_manuscript",
                 "great_cleanup", "new_year_bell"])
    private static let waiting = game(points: [.art: 1200, .tech: 700, .trade: 12], relics: [], waiting: true)

    private static var studying: GameState {
        var state = midGame
        for (category, files) in [(Category.art, 10), (.music, 1)] {
            var study = Study(startedAt: Date())
            for _ in 0..<files { study.add(.full) }
            state.villages[0].studies[category] = study
        }
        return state
    }

    private static func game(points: [Category: Double], relics: Set<String>, waiting: Bool = false) -> GameState {
        let village = Village(region: .meadow, points: points)
        return GameState(villages: [village], activeVillageID: village.id, foundRelics: relics, expeditionWaiting: waiting)
    }

    private static func makeWindows(_ state: GameState, watching: Bool,
                                    settings: AppSettings = AppSettings(),
                                    updater: Updater? = nil) -> (AppWindows, WallpaperManager) {
        let game = GameController(store: nil, state: state, settings: settings)
        game.pretend(watching: watching)
        let wallpaper = wallpaper(game)
        let windows = AppWindows(game: game, login: LoginItem(live: false, isOn: true), wallpaper: wallpaper, art: AtlasArt(), updater: updater ?? noUpdates)
        windows.pretend(newRelics: ["monday_mug", "new_year_bell"])
        return (windows, wallpaper)
    }

    /// Never changes a wallpaper and never writes a picture.
    private static func wallpaper(_ game: GameController) -> WallpaperManager {
        WallpaperManager(game: game, development: DevelopmentRun(environment: ["DV_DATA_DIR": ""]),
                         usualFolder: URL(fileURLWithPath: "/nowhere"), standInFolder: nil)
    }

    private static func dump(_ title: String, _ state: GameState, watching: Bool, settings: AppSettings = AppSettings(),
                             newRelics: Int = 0, updater: Updater? = nil) {
        let game = GameController(store: nil, state: state, settings: settings)
        game.pretend(watching: watching)
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: AtlasArt(), updater: noUpdates)
        if newRelics > 0 { windows.pretend(newRelics: Set(state.foundRelics.prefix(newRelics))) }
        let menu = StatusMenu(game: game, windows: windows, updater: updater ?? noUpdates)
        let block = menu.menu.items[0]
        print("== \(title) (\(L10n.language)): menu \(menu.menu.size.width) wide, its block \(block.view?.frame.width ?? 0)")
        for item in menu.menu.items {
            guard !item.isSeparatorItem else { print("  ----"); continue }
            let text = (item.view == nil ? item.title : item.accessibilityLabel() ?? "").split(separator: "\n").joined(separator: "\n    ")
            let badge = item.badge?.stringValue.map { "  [\($0)]" } ?? ""
            let key = item.keyEquivalent.isEmpty ? "" : "  (Command-\(item.keyEquivalent.uppercased()))"
            print("  \(text)\(badge)\(key)\(item.isEnabled ? "" : "  - disabled")")
        }
    }

    /// Closing the guide the first time counts, but only its button changes the login item; seeing it again changes
    /// nothing. Closing the question that comes next is a no.
    private static func checkGuide() {
        for (wanted, button) in [(true, true), (false, true), (true, false), (false, false)] {
            var settings = AppSettings()
            settings.launchAtLogin = wanted
            let game = GameController(store: nil, state: .fresh(), settings: settings)
            let login = LoginItem(live: false, isOn: !wanted)
            let windows = AppWindows(game: game, login: login, wallpaper: wallpaper(game), art: AtlasArt(), updater: noUpdates)
            let window = windows.pretendOpen(.guide)
            let before = (game.settings.onboardingShown, login.isOn)
            if button {
                windows.pretendGuideButton()
            } else {
                window.layoutIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
                window.performKeyEquivalent(with: escape)
            }
            let after = (game.settings.onboardingShown, login.isOn)
            login.set(!wanted)
            windows.pretendOpen(.guide).close()
            print("guide closed by \(button ? "button" : "Esc"), start at login \(wanted): \(before) -> \(after), again -> \(login.isOn)")
            let asks = game.settings.asksAboutWallpaper(canReadTrash: true)
            windows.pretendOpen(.wallpaper).close()
            print("  wallpaper question closed: asks \(asks) -> \(game.settings.asksAboutWallpaper(canReadTrash: true)), matches \(game.settings.wallpaperMatches)")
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
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: AtlasArt(), updater: noUpdates)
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
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper(game), art: AtlasArt(), updater: noUpdates)
        let window = windows.make(.guide)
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
