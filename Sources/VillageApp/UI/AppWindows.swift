import AppKit
import SwiftUI
import VillageCore

/// The app's ordinary windows, at most one of each.
@MainActor
final class AppWindows: NSObject, NSWindowDelegate {
    enum Kind {
        case guide, relicBook, settings
    }

    /// Quitting closes the windows too, but then it is not the user who closes them.
    var quitting = false

    private let game: GameController
    private let login: LoginItem
    private let art: ArtProvider
    private var open: [Kind: NSWindow] = [:]
    /// Known when the relic book was last closed, or when the app started.
    private var seenRelics: Set<String>

    init(game: GameController, login: LoginItem, art: ArtProvider) {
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
        NSApp.activate()
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()   // activating can be refused, when nobody clicked anything
    }

    func make(_ kind: Kind) -> NSWindow {
        switch kind {
        case .guide:
            return makeWindow(.appName, OnboardingView(game: game, firstTime: !game.settings.onboardingShown) {
                [weak self] in self?.open[.guide]?.performClose(nil)
            })
        case .relicBook:
            return makeWindow(.relicBook, RelicBookView(game: game, art: art, seen: seenRelics),
                              size: NSSize(width: 860, height: 680))
        case .settings:
            return makeWindow(.settings, SettingsView(game: game, login: login) {
                [weak self] in self?.show(.guide)
            }, size: NSSize(width: 480, height: 800))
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
    }

    func windowWillClose(_ notification: Notification) {
        guard !quitting, let kind = open.first(where: { $0.value === notification.object as? NSWindow })?.key else { return }
        open[kind] = nil
        switch kind {
        case .guide: guideClosed()
        case .relicBook: seenRelics = game.state.foundRelics
        case .settings: break
        }
    }

    /// The first time, however the guide was closed, the choice it shows takes effect.
    /// Quitting does not count: macOS may quit the app to give it permission, and then the guide comes back.
    private func guideClosed() {
        guard !game.settings.onboardingShown else { return }
        game.settings.onboardingShown = true
        if login.isOn != game.settings.launchAtLogin { login.set(game.settings.launchAtLogin) }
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
