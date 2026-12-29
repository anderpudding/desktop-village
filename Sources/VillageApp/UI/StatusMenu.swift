import AppKit
import Combine
import SwiftUI
import VillageCore

/// The house in the menu bar: how the village is doing, and the way to everything else.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private struct Contents: Equatable {
        var status: VillageStatus
        var watching: Bool
        var paused: Bool
        var newRelics: Int
        var waitingVersion: String?
    }

    let menu = NSMenu()
    private let game: GameController
    private let windows: AppWindows
    private let updater: Updater
    private var item: NSStatusItem?
    private var shown: Contents?
    private var changes: AnyCancellable?

    init(game: GameController, windows: AppWindows, updater: Updater) {
        self.game = game
        self.windows = windows
        self.updater = updater
        super.init()
        menu.autoenablesItems = false
        menu.delegate = self
        // Announced just before the change, hence the detour.
        changes = game.objectWillChange.merge(with: updater.objectWillChange).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
        refresh()
    }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "house.lodge", accessibilityDescription: L10n.t(.appName))
        item.button?.toolTip = L10n.t(.appName)
        item.menu = menu
        self.item = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
    }

    private func refresh() {
        let contents = Contents(status: VillageStatus(game.state), watching: game.watching,
                                paused: game.settings.paused, newRelics: windows.newRelicCount,
                                waitingVersion: updater.waitingVersion)
        guard contents != shown else { return }   // rebuilding an open menu loses the highlight
        shown = contents
        build(contents)
    }

    private func build(_ contents: Contents) {
        menu.removeAllItems()
        menu.addItem(statusItem(contents))
        if !contents.watching { add(.observerHint, #selector(openGuide)) }
        if let version = contents.waitingVersion {
            let get = add(.getUpdate, #selector(Updater.checkForUpdates))
            get.title = L10n.t(.getUpdate, version)
            get.target = updater   // which shows the version that is waiting
        }
        menu.addItem(.separator())
        let book = add(.relicBookItem, #selector(openRelicBook))
        if contents.newRelics > 0 {
            book.badge = NSMenuItemBadge(string: L10n.t(.newRelics, "\(contents.newRelics)"))
        }
        add(.settingsItem, #selector(openSettings), key: ",")
        let check = add(.checkForUpdates, #selector(Updater.checkForUpdates))
        check.target = updater
        check.isEnabled = updater.isOn
        menu.addItem(.separator())
        add(.quit, #selector(NSApplication.terminate(_:)), key: "q").target = NSApp
    }

    @discardableResult
    private func add(_ title: L10n.Key, _ action: Selector?, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: L10n.t(title), action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    /// A view, because ordinary items that do nothing are too faint to read.
    private func statusItem(_ contents: Contents) -> NSMenuItem {
        let status = contents.status
        let note = contents.paused ? L10n.t(.pausedNote) : nil
        let lines = ["\(status.stage) \(status.level)", status.next]
            + status.research.map { "\($0.name) \($0.level), \($0.points), \($0.next)" }
            + [note].compactMap { $0 }
        let item = NSMenuItem()
        // Not as the title: the menu would be as wide as that, although nobody sees it.
        item.title = ""
        item.setAccessibilityLabel(lines.joined(separator: "\n"))
        let view = NSHostingView(rootView: StatusBlock(status: status, note: note))
        view.frame.size = view.fittingSize
        item.view = view
        return item
    }

    @objc private func openGuide() { windows.show(.guide) }
    @objc private func openRelicBook() { windows.show(.relicBook) }
    @objc private func openSettings() { windows.show(.settings) }
}

/// The village's ledger, in a wooden frame.
struct StatusBlock: View {
    @Environment(\.village) private var village
    let status: VillageStatus
    let note: String?

    var body: some View {
        WholePixels { content }
            .fixedSize()
            .accessibilityElement(children: .combine)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(status.stage).font(VillageFont.heading)
                    Text(status.level).font(VillageFont.heading).foregroundStyle(village.muted)
                }
                Text(status.next).foregroundStyle(village.muted)
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 5) {
                ForEach(status.research, id: \.category) { research in
                    GridRow {
                        HStack(spacing: 8) {
                            UIPicture(name: "ui/sign-\(research.category.rawValue)").frame(width: 18, height: 20)
                            Text(research.name)
                        }
                        .fixedSize()   // the grid can make this column a little too narrow
                        Text(research.level)
                        Text(research.points).gridColumnAlignment(.trailing)
                        Text(research.next).foregroundStyle(village.muted)
                    }
                }
            }
            if let note { Text(note).foregroundStyle(village.muted) }
        }
        .font(.system(size: 13).monospacedDigit())
        .lineLimit(1)   // or a row can come out two lines tall
        .foregroundStyle(village.ink)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(village.paper)
        .padding(16)
        .fixedSize()
        .villageFrame("wood")
        .padding(.horizontal, 6)
    }
}
