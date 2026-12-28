import AppKit
import os
import VillageCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "app")

    private let power = PowerMonitor()
    private let game: GameController
    private let art: ArtProvider
    private let wallpaper: WallpaperManager
    private let windows: AppWindows
    private let statusMenu: StatusMenu
    private let updater = Updater()
    private var desktops: [String: DesktopWindowController] = [:]
    private let demo: DemoOptions
    private var demoTimer: Timer?
    private var artStudyTimer: Timer?
    private var recheck: Timer?
    /// Nil for a made-up village, which is never saved.
    private let store: SaveStore?

    init(demo: DemoOptions) {
        self.demo = demo
        art = demo.makeArt()
        #if DV_RELEASE
        let studySeconds: TimeInterval? = nil
        #else
        let studySeconds = demo.studySeconds
        #endif
        if let village = demo.village {
            // Made up: never saved, and the real save is not even read.
            store = nil
            game = GameController(store: nil, state: GameState(villages: [village], activeVillageID: village.id),
                                  settings: AppSettings(), fixedDuration: studySeconds)
        } else {
            let store = SaveStore(directory: Self.saveDirectory)
            self.store = store
            game = GameController(store: store, state: store.loadGame(), settings: store.loadSettings(),
                                  fixedDuration: studySeconds)
        }
        let login = LoginItem(live: demo.village == nil && Self.standInDirectory == nil,
                              isOn: game.settings.launchAtLogin)
        wallpaper = WallpaperManager(
            game: game, development: DevelopmentRun(environment: ProcessInfo.processInfo.environment),
            usualFolder: Self.wallpapers(in: Self.usualDirectory), standInFolder: Self.standInDirectory.map(Self.wallpapers))
        windows = AppWindows(game: game, login: login, wallpaper: wallpaper, art: art, updater: updater)
        statusMenu = StatusMenu(game: game, windows: windows, updater: updater)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DV_RELEASE
        if !Launch.isInstalled(Bundle.main.bundleURL, home: FileManager.default.homeDirectoryForCurrentUser), !staysHere() {
            NSApp.terminate(nil)
            return
        }
        #endif
        game.onChange = { [weak self] in self?.syncDesktops() }
        wallpaper.onByHand = { [weak self] in self?.windows.show(.settings) }
        game.onNewPicture = { [weak self] in self?.wallpaper.note($0) }
        game.onDeletions = { [weak self] village, categories in
            self?.desktops.values.filter { $0.villageID == village }.forEach { $0.present(categories) }
        }

        updater.onFinished = { [weak self] in self?.windows.handBackFocus() }

        power.onChange = { [weak self] fps in
            Self.log.notice("power changed: \(fps) fps")
            self?.desktops.values.forEach { $0.framesPerSecond = fps }
        }
        power.start()
        Self.log.notice("started at \(self.power.framesPerSecond) fps")

        NotificationCenter.default.addObserver(
            self, selector: #selector(environmentChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(
                self, selector: #selector(environmentChanged), name: name, object: nil)
        }

        // Showing or hiding the Dock does not always send a notification, and the sky follows the clock.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncDesktops() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        recheck = timer

        syncDesktops()
        game.startup()
        wallpaper.start()
        NSApp.mainMenu = MainMenu.make(settings: #selector(openSettings))
        statusMenu.install()
        updater.start()
        if needsGuide {
            windows.show(.guide)
        } else if demo.village == nil && game.settings.asksAboutWallpaper(canReadTrash: game.watching) {
            windows.askAboutWallpaper()
        }
        #if !DV_RELEASE
        if demo.dropsFiles { startDemoDrops() }
        if demo.cyclesResearchArt { startArtStudy() }
        #endif
        tellAboutTheSave()
    }

    /// The user would otherwise only see a new village, and not know that the old one is still there.
    private func tellAboutTheSave() {
        guard let store, let message = SaveTrouble.message(store.troubles) else { return }
        Self.log.error("the save could not all be loaded (\(store.troubles.count) problem(s))")
        DispatchQueue.main.async { [self] in   // after the windows of the launch
            let alert = Self.makeSaveAlert(message)
            NSApp.activate()
            let answer = alert.runModal()
            if answer == .alertSecondButtonReturn, let name = message.backup {
                NSWorkspace.shared.activateFileViewerSelecting([store.url(ofBackup: name)])
            }
            windows.handBackFocus()
        }
    }

    static func makeSaveAlert(_ message: (title: String, text: String, backup: String?)) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message.title
        alert.informativeText = message.text
        alert.addButton(withTitle: L10n.t(.saveOK))
        if message.backup != nil { alert.addButton(withTitle: L10n.t(.saveShowFile)) }
        return alert
    }

    /// Asks whether to go on from a place where much does not work.
    private func staysHere() -> Bool {
        NSApp.activate()
        return Self.makeMoveAlert().runModal() == .alertSecondButtonReturn
    }

    static func makeMoveAlert() -> NSAlert {
        let alert = NSAlert()
        alert.messageText = L10n.t(.moveTitle)
        alert.informativeText = L10n.t(.moveText)
        alert.addButton(withTitle: L10n.t(.quit))
        alert.addButton(withTitle: L10n.t(.moveOpenAnyway))
        return alert
    }

    func applicationWillTerminate(_ notification: Notification) {
        recheck?.invalidate()
        demoTimer?.invalidate()
        artStudyTimer?.invalidate()
        power.stop()
        wallpaper.stop()
        game.shutdown()
        desktops.values.forEach { $0.close() }
        desktops = [:]
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        windows.quitting = true
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Opening the app again is the way in when the menu bar is too full to show the house.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        windows.show(needsGuide ? .guide : .settings)
        return false
    }

    /// Not for a made-up village: it would be back every time.
    private var needsGuide: Bool { demo.village == nil && !game.settings.onboardingShown }

    @objc private func openSettings() {
        windows.show(.settings)
    }

    @objc private func environmentChanged(_ notification: Notification) {
        syncDesktops()
    }

    /// Brings windows, ground height and sky in line with the screens as they are now.
    /// Does nothing when nothing changed, so it is safe to call on every notification and poll.
    private func syncDesktops() {
        let keys = NSScreen.displayKeys(for: NSScreen.screens)
        var screens: [String: NSScreen] = [:]
        for screen in NSScreen.screens {
            if let key = keys[screen.displayID], screens[key] == nil { screens[key] = screen }
        }
        // The screen with the menu bar; NSScreen.main would follow keyboard focus.
        let mainKey = NSScreen.screens.first.flatMap { keys[$0.displayID] } ?? ""
        let wanted = wantedContent(screenIDs: Array(screens.keys), mainKey: mainKey)

        let plan = WindowPlan(open: Set(desktops.keys), wanted: wanted)
        for key in plan.remove {
            desktops.removeValue(forKey: key)?.close()
        }
        for key in plan.add {
            guard let screen = screens[key] else { continue }
            let controller = DesktopWindowController(screen: screen, art: art)
            controller.framesPerSecond = power.framesPerSecond
            desktops[key] = controller
        }
        var settings = game.settings
        if let sky = demo.sky { settings.skyMode = .fixed(sky) }
        for (key, controller) in desktops {
            guard let screen = screens[key], let content = wanted[key] else { continue }
            controller.update(for: screen, content: content, villages: game.state.villages, settings: settings)
            controller.refreshRunState()
        }
        wallpaper.update(screens.map { key, screen in
            WallpaperManager.Screen(key: key, screen: screen, content: wanted[key] ?? .off,
                                    view: desktops[key]?.view, sky: desktops[key]?.sky)
        })
    }

    private func wantedContent(screenIDs: [String], mainKey: String) -> [String: ScreenContent] {
        let state = game.state
        var saved = game.settings.screens
        #if !DV_RELEASE
        if ProcessInfo.processInfo.environment["DV_ALL_SCREENS"] == "1" {
            saved = ScreenAssignment.showingAllScreens(saved: saved, screenIDs: screenIDs, mainScreenID: mainKey)
            // With a made-up village, every screen gets it: the heaviest case, for measuring.
            if demo.village != nil { for id in screenIDs { saved[id] = .village(state.activeVillageID) } }
        }
        #endif
        return ScreenAssignment.resolve(
            screenIDs: screenIDs, mainScreenID: mainKey, saved: saved,
            activeVillage: state.activeVillageID,
            existingVillages: Set(state.villages.map(\.id)))
    }

    #if !DV_RELEASE
    /// Development aid: a file of a random category falls every three seconds.
    private func startDemoDrops() {
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                let category = Category.allCases.randomElement()!
                self?.desktops.values.forEach { $0.present([category]) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        demoTimer = timer
    }

    private func startArtStudy() {
        guard let study = art as? ResearchArtStudy else { return }
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                study.advance()
                self.desktops.values.forEach { $0.view.reloadArt() }
                Self.log.notice("research art study: level \(study.level, privacy: .public)")
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        artStudyTimer = timer
    }
    #endif

    /// `DV_DATA_DIR=<folder>` (development only) replaces the usual place for the save.
    private static var standInDirectory: URL? {
        #if DV_RELEASE
        return nil
        #else
        guard let path = ProcessInfo.processInfo.environment["DV_DATA_DIR"], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
        #endif
    }

    static var saveDirectory: URL { standInDirectory ?? usualDirectory }

    /// Still under the name the app had up to 0.1.0, or people would lose their villages.
    private static var usualDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DesktopVillage", isDirectory: true)
    }

    private static func wallpapers(in directory: URL) -> URL {
        directory.appendingPathComponent("Wallpapers", isDirectory: true)
    }
}
