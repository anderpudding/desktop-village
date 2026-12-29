import AppKit
import Testing
import VillageCore
@testable import VillageApp

@MainActor
@Suite struct StatusMenuTests {
    /// The wooden frame reaches from one side of the menu to the other.
    @Test func theMenuIsAsWideAsTheLedger() throws {
        let game = GameController(store: nil, state: .fresh(), settings: AppSettings())
        let wallpaper = WallpaperManager(game: game, development: DevelopmentRun(environment: ["DV_DATA_DIR": ""]),
                                         usualFolder: URL(fileURLWithPath: "/nowhere"), standInFolder: nil)
        let updater = Updater(feed: nil)
        let windows = AppWindows(game: game, login: LoginItem(live: false), wallpaper: wallpaper, art: AtlasArt(), updater: updater)
        let menu = StatusMenu(game: game, windows: windows, updater: updater).menu
        let ledger = try #require(menu.items.first), view = try #require(ledger.view)
        #expect(menu.size.width == view.frame.width)
        // VoiceOver still reads all of it.
        let label = try #require(ledger.accessibilityLabel())
        for category in VillageApp.Category.allCases { #expect(label.contains(category.localizedName)) }
    }
}
