import AppKit
import SwiftUI
import VillageCore

/// The app's ordinary windows, at most one of each.
@MainActor
final class AppWindows: NSObject, NSWindowDelegate {
    enum Kind {
        case guide, relicBook, settings
        /// Asks whether the Mac wallpaper may show the village.
        case wallpaper
    }

    /// Quitting closes the windows too, but then it is not the user who closes them.
    var quitting = false

    private let game: GameController
    private let login: LoginItem
    private let wallpaper: WallpaperManager
    private let art: ArtProvider
    private var open: [Kind: NSWindow] = [:]
    /// How the guide is being left, when not by closing its window.
    private var guideExit = GuideOutcome.Exit.closed
    /// Known when the relic book was last closed, or when the app started.
    private var seenRelics: Set<String>

    init(game: GameController, login: LoginItem, wallpaper: WallpaperManager, art: ArtProvider) {
        self.wallpaper = wallpaper
        self.game = game
        self.login = login
        self.art = art
        seenRelics = game.state.foundRelics
    }

    var newRelicCount: Int { game.state.foundRelics.subtracting(seenRelics).count }

    /// Opens a window, or brings it forward when it is open already.
    func show(_ kind: Kind) {
        let window = open[kind] ?? make(kind)
        open[kind] = window
        NSApp.unhideWithoutActivation()
        NSApp.activate()
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()   // activating can be refused, when nobody clicked anything
    }

    func make(_ kind: Kind) -> NSWindow {
        wallpaper.checkRestorable()
        switch kind {
        case .guide:
            let firstTime = !game.settings.onboardingShown
            return makeWindow(.appName, OnboardingView(game: game, wallpaper: wallpaper, firstTime: firstTime) { [weak self] exit in
                self?.leaveGuide(exit)
            })
        case .wallpaper:
            return makeWindow(.appName, WallpaperQuestionView(wallpaper: wallpaper) { [weak self] sync in
                self?.game.settings.answerWallpaper(sync: sync)
                self?.open[.wallpaper]?.performClose(nil)
            })
        case .relicBook:
            return makeWindow(.relicBook, RelicBookView(game: game, art: art, seen: seenRelics),
                              size: NSSize(width: 860, height: 680))
        case .settings:
            return makeWindow(.settings, SettingsView(game: game, login: login, wallpaper: wallpaper) {
                [weak self] in self?.show(.guide)
            }, size: NSSize(width: 480, height: 880))
        }
    }

    /// With a `size` to start from, the window can be resized; otherwise it is as big as its contents.
    private func makeWindow(_ title: L10n.Key, _ content: some View, size: NSSize? = nil) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = L10n.t(title)
        window.styleMask = [.titled, .closable]
        if let size {
            window.styleMask.formUnion([.miniaturizable, .resizable])
            let room = NSScreen.main?.visibleFrame.height ?? size.height
            window.setContentSize(NSSize(width: size.width, height: min(size.height, room - 60)))
        }
        window.collectionBehavior = .moveToActiveSpace
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.delegate = self
        window.center()
        return window
    }

    func windowDidBecomeKey(_ notification: Notification) {
        // Back from System Settings, perhaps.
        game.checkAccess()
        login.refresh()
        wallpaper.checkRestorable()
    }

    func windowWillClose(_ notification: Notification) {
        if quitting { guideExit = .quit }
        guard let kind = open.first(where: { $0.value === notification.object as? NSWindow })?.key else { return }
        open[kind] = nil
        switch kind {
        case .guide: guideClosed()
        case .relicBook: seenRelics = game.state.foundRelics
        case .settings, .wallpaper: break
        }
        if !quitting { handBackFocus() }
    }

    /// Without windows the app must not stay in front: Command-Q meant for another app would quit the village.
    private func handBackFocus() {
        DispatchQueue.main.async { [self] in   // another window may be opening in its place
            if open.isEmpty, !quitting { NSApp.hide(nil) }   // the village cannot be hidden
        }
    }

    private func leaveGuide(_ exit: GuideOutcome.Exit) {
        guideExit = exit
        open[.guide]?.performClose(nil)
    }

    private func guideClosed() {
        let outcome = GuideOutcome(guideExit, shownBefore: game.settings.onboardingShown,
                                   wantsLogin: game.settings.launchAtLogin, loginIsOn: login.isOn)
        guideExit = .closed
        var settings = game.settings
        if outcome.finished { settings.onboardingShown = true }
        if outcome.answersWallpaper, !settings.wallpaperAnswered { settings.answerWallpaper(sync: settings.wallpaperSync) }
        game.settings = settings
        if let on = outcome.setLogin { login.set(on) }
    }
}

#if DEBUG
extension AppWindows {
    func pretend(newRelics: Set<String>) { seenRelics.subtract(newRelics) }

    /// Opens a window without showing it.
    func pretendOpen(_ kind: Kind) -> NSWindow {
        let window = make(kind)
        open[kind] = window
        return window
    }
}
#endif
