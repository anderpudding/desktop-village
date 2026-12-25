import AppKit
import VillageCore

/// Never seen, as the app has no menu bar of its own, but its keyboard shortcuts work in our windows.
@MainActor
enum MainMenu {
    static func make(settings: Selector) -> NSMenu {
        let main = NSMenu()

        let app = add(to: main, .appName)
        app.addItem(withTitle: L10n.t(.settingsItem), action: settings, keyEquivalent: ",")
        // Quitting would take the village off the desktop, so Command-Q in one of our windows only closes it, like
        // Command-W. To quit, there is the item in the status menu.
        app.addItem(withTitle: L10n.t(.closeWindow), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "q")

        let edit = add(to: main, .editMenu)
        edit.addItem(withTitle: L10n.t(.undo), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L10n.t(.redo), action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: L10n.t(.cut), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L10n.t(.copy), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L10n.t(.paste), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L10n.t(.selectAll), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = add(to: main, .windowMenu)
        window.addItem(withTitle: L10n.t(.minimize), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: L10n.t(.closeWindow), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        return main
    }

    private static func add(to main: NSMenu, _ title: L10n.Key) -> NSMenu {
        let item = NSMenuItem()
        let submenu = NSMenu(title: L10n.t(title))
        item.submenu = submenu
        main.addItem(item)
        return submenu
    }
}
