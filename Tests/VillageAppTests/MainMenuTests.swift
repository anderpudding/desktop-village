import AppKit
import Testing
@testable import VillageApp

@MainActor
@Suite struct MainMenuTests {
    private func items(_ menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { [$0] + ($0.submenu.map(items) ?? []) }
    }

    @Test func commandQInOurWindowsClosesThemInsteadOfQuitting() {
        let all = items(MainMenu.make(settings: #selector(NSApplication.orderFrontStandardAboutPanel(_:))))
        let q = all.filter { $0.keyEquivalent == "q" && $0.keyEquivalentModifierMask == .command }
        #expect(q.count == 1)
        #expect(q.first?.action == #selector(NSWindow.performClose(_:)))
        #expect(!all.contains { $0.action == #selector(NSApplication.terminate(_:)) })
    }
}
