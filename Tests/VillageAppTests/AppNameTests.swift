import Foundation
import Testing
@testable import VillageApp

@MainActor
@Suite struct AppNameTests {
    /// The app was called DesktopVillage up to 0.1.0. Looking anywhere else, it would not find people's villages.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DV_DATA_DIR"] == nil))
    func theSaveStaysWhereItWas() {
        #expect(AppDelegate.saveDirectory.path.hasSuffix("/Library/Application Support/DesktopVillage"))
    }
}
