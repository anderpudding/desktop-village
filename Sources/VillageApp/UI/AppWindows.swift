import AppKit
import SwiftUI
import VillageCore

/// The app's ordinary windows, at most one of each.
@MainActor
final class AppWindows: NSObject, NSWindowDelegate {
    enum Kind {
        case guide, relicBook, settings
        /// Asks about the wallpapers of this Mac.
        case wallpaper
    }

    /// Quitting closes the windows too, but then it is not the user who closes them.
    var quitting = false

    private let game: GameController
    private let login: LoginItem
    private let wallpaper: WallpaperManager
    private let art: ArtProvider
    private let updater: Updater
    private var open: [Kind: NSWindow] = [:]
    private var wallpaperQuestion = WallpaperQuestion.match
    private var wallpaperAnswer: Task<Void, Never>?
    /// The guide is being closed with one of its own buttons.
    private var guideButtonPressed = false
    /// Known when the relic book was last closed, or when the app started.
    private var seenRelics: Set<String>

    init(game: GameController, login: LoginItem, wallpaper: WallpaperManager, art: ArtProvider, updater: Updater) {
        self.wallpaper = wallpaper
        self.game = game
        self.login = login
        self.art = art
        self.updater = updater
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

    /// Whatever the question was about before.
    func askAboutWallpaper(_ question: WallpaperQuestion = .match) {
        wallpaperAnswer?.cancel()
        open.removeValue(forKey: .wallpaper)?.close()   // not the user's doing
        wallpaperQuestion = question
        show(.wallpaper)
    }

    func make(_ kind: Kind) -> NSWindow {
        wallpaper.check()
        switch kind {
        case .guide:
            return makeWindow(.appName, OnboardingView(
                game: game, firstTime: !game.settings.onboardingShown, updates: updater.isOn,
                close: { [weak self] in self?.closeGuide() },
                dismiss: { [weak self] in self?.open[.guide]?.performClose(nil) }))
        case .wallpaper:
            return makeWindow(.appName, WallpaperQuestionView(wallpaper: wallpaper, question: wallpaperQuestion) {
                [weak self] in self?.answerWallpaper($0)
            }, class: QuestionWindow.self)
        case .relicBook:
            return makeWindow(.relicBook, RelicBookView(game: game, art: art, seen: seenRelics),
                              size: NSSize(width: 860, height: 680))
        case .settings:
            return makeWindow(.settings, SettingsView(
                game: game, login: login, wallpaper: wallpaper,
                showGuide: { [weak self] in self?.show(.guide) },
                askAboutWallpaper: { [weak self] in self?.askAboutWallpaper($0) }
            ), size: NSSize(width: 480, height: 880))
        }
    }

    /// With a `size` to start from, the window can be resized; otherwise it is as big as its contents.
    private func makeWindow(_ title: L10n.Key, _ content: some View, size: NSSize? = nil,
                            class: NSWindow.Type = NSWindow.self) -> NSWindow {
        let window = `class`.init(contentViewController: NSHostingController(rootView: content))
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
        wallpaper.check()
    }

    func windowWillClose(_ notification: Notification) {
        guard let kind = open.first(where: { $0.value === notification.object as? NSWindow })?.key else { return }
        open[kind] = nil
        switch kind {
        case .guide: guideClosed()
        case .relicBook: seenRelics = game.state.foundRelics
        case .wallpaper:
            wallpaperAnswer?.cancel()
            if !quitting, wallpaperQuestion == .match { game.settings.dismissWallpaperQuestion() }
        case .settings: break
        }
        if !quitting { handBackFocus() }
    }

    /// Without windows the app must not stay in front: keys meant for another app, such as Command-Q, would come here.
    func handBackFocus() {
        DispatchQueue.main.async { [self] in   // another window may be opening in its place
            // The updater has windows too.
            let othersOpen = NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) }
            if open.isEmpty, !othersOpen, !quitting { NSApp.hide(nil) }   // the village cannot be hidden
        }
    }

    private func answerWallpaper(_ yes: Bool) {
        if !yes {
            wallpaperAnswer?.cancel()
            switch wallpaperQuestion {
            // Asked because of a display that stands in the way, a no leaves things as they are.
            case .match: if !game.settings.wallpaperMatches { game.settings.answerWallpaper(sync: false) }
            case .restore: wallpaper.cancelRestore()
            }
            open[.wallpaper]?.performClose(nil)
            return
        }
        guard wallpaperAnswer == nil else { return }
        wallpaperAnswer = Task { [self] in
            defer { wallpaperAnswer = nil }
            guard !Task.isCancelled else { return }
            switch wallpaperQuestion {
            case .match: guard await wallpaper.match() else { return }
            case .restore: guard await wallpaper.goOnRestoring() else { return }
            }
            guard !Task.isCancelled else { return }
            open[.wallpaper]?.performClose(nil)
        }
    }

    private func closeGuide() {
        guideButtonPressed = true
        open[.guide]?.close()
        guideButtonPressed = false
    }

    private func guideClosed() {
        let outcome = GuideOutcome(quitting: quitting, shownBefore: game.settings.onboardingShown, byButton: guideButtonPressed,
                                   hasAccess: game.watching, wantsLogin: game.settings.launchAtLogin, loginIsOn: login.isOn)
        if outcome.finished { game.settings.onboardingShown = true }
        if let on = outcome.setLogin { login.set(on) }
        if outcome.asksAboutWallpaper, game.settings.asksAboutWallpaper(canReadTrash: game.watching) {
            DispatchQueue.main.async { [self] in askAboutWallpaper() }   // once the guide is gone
        }
    }
}

#if DEBUG
extension AppWindows {
    func pretend(newRelics: Set<String>) { seenRelics.subtract(newRelics) }

    func pretendGuideButton() { closeGuide() }

    /// Opens a window without showing it.
    func pretendOpen(_ kind: Kind) -> NSWindow {
        let window = make(kind)
        open[kind] = window
        return window
    }
}
#endif
