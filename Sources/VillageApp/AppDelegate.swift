import AppKit
import os
import VillageCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "app")

    private struct Desktop {
        let controller: DesktopWindowController
        let view: FlatSceneView
    }

    private let power = PowerMonitor()
    private var settings = AppSettings()
    private var state = GameState.fresh()
    private var desktops: [String: Desktop] = [:]
    private var recheck: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let store = SaveStore(directory: Self.saveDirectory)
        settings = store.loadSettings()
        state = store.loadGame()

        power.onChange = { [weak self] fps in
            Self.log.notice("power changed: \(fps) fps")
            self?.desktops.values.forEach { $0.controller.framesPerSecond = fps }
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

        // Showing or hiding the Dock does not always send a notification.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncDesktops() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        recheck = timer

        syncDesktops()
    }

    func applicationWillTerminate(_ notification: Notification) {
        recheck?.invalidate()
        power.stop()
        desktops.values.forEach { $0.controller.close() }
        desktops = [:]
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
            desktops.removeValue(forKey: key)?.controller.close()
        }
        for key in plan.add {
            guard let screen = screens[key] else { continue }
            let view = FlatSceneView(frame: NSRect(origin: .zero, size: screen.frame.size))
            show(wanted[key], on: view, screen: screen)
            let controller = DesktopWindowController(screen: screen, content: view)
            controller.framesPerSecond = power.framesPerSecond
            desktops[key] = Desktop(controller: controller, view: view)
        }
        for key in plan.keep {
            guard let screen = screens[key], let desktop = desktops[key] else { continue }
            desktop.controller.updateFrame(for: screen)
            show(wanted[key], on: desktop.view, screen: screen)
            desktop.controller.refreshRunState()
        }
    }

    private func wantedContent(screenIDs: [String], mainKey: String) -> [String: ScreenContent] {
        var saved = settings.screens
        if ProcessInfo.processInfo.environment["DV_ALL_SCREENS"] == "1" {
            saved = ScreenAssignment.showingAllScreens(saved: saved, screenIDs: screenIDs, mainScreenID: mainKey)
        }
        return ScreenAssignment.resolve(
            screenIDs: screenIDs, mainScreenID: mainKey, saved: saved,
            activeVillage: state.activeVillageID,
            existingVillages: Set(state.villages.map(\.id)))
    }

    private func show(_ content: ScreenContent?, on view: FlatSceneView, screen: NSScreen) {
        let look = FlatSceneView.Look(
            sky: DayPhase.resolve(settings.skyMode, at: Date(), calendar: .current),
            hasGround: content != .skyOnly,
            groundInset: GroundInset.points(
                frame: screen.frame, visibleFrame: screen.visibleFrame, placement: settings.dockPlacement))
        guard view.look != look else { return }
        view.show(look)
        Self.log.notice("\(screen.displayKey, privacy: .public): sky \(look.sky.rawValue, privacy: .public), ground \(look.hasGround), inset \(Double(look.groundInset)) pt")
    }

    private static var saveDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DesktopVillage", isDirectory: true)
    }
}
