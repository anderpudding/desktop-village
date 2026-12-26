import Foundation
import os
import Testing
import VillageCore
@testable import VillageApp

private final class WallpaperDrive: Sendable {
    let answer = DispatchSemaphore(value: 0)
    private let blocked = OSAllocatedUnfairLock(initialState: false)
    var isBlocked: Bool {
        get { blocked.withLock { $0 } }
        set { blocked.withLock { $0 = newValue } }
    }

    @Sendable func look(_ url: URL) -> Bool {
        if isBlocked { answer.wait(); return false }
        return true
    }
}

@MainActor
@Suite struct WallpaperManagerTests {
    private let folder = URL(fileURLWithPath: "/tmp/dv-test-wallpapers", isDirectory: true)
    private let photo = URL(fileURLWithPath: "/Volumes/nas/photo.jpg", isDirectory: false)
    private let moving = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic", isDirectory: false)

    private func fixture(_ probe: FileProbe) -> (GameController, WallpaperManager) {
        var settings = AppSettings()
        settings.answerWallpaper(sync: false)
        settings.seenDisplays = ["A": SeenDisplay(name: "A", wallpaper: photo, isShown: true),
                                 "B": SeenDisplay(name: "B", wallpaper: moving, isShown: false)]
        let game = GameController(store: nil, state: .fresh(), settings: settings)
        let displays = [DisplayWallpaper(key: "A", url: photo, isShown: true),
                        DisplayWallpaper(key: "B", url: moving, isShown: false)]
        let manager = WallpaperManager(game: game, development: DevelopmentRun(environment: [:]),
                                       usualFolder: folder, standInFolder: nil, files: probe,
                                       readDisplays: { displays })
        return (game, manager)
    }

    @Test func consentWaitsForFilesAndRejectsANewWarning() async {
        let drive = WallpaperDrive()
        let probe = FileProbe(patience: 0.05, look: drive.look)
        await probe.refresh([photo])
        let (game, manager) = fixture(probe)
        drive.isBlocked = true
        defer { drive.answer.signal() }
        manager.check()
        #expect(manager.notRestorable.map(\.key) == ["B"])

        #expect(await manager.match() == false)
        #expect(!game.settings.wallpaperSync)
        #expect(Set(manager.notRestorable.map(\.key)) == ["A", "B"])
        // Once the new warning has been shown, the user can agree to it.
        #expect(await manager.match())
        #expect(game.settings.wallpaperSync)
    }

    @Test func closingTheQuestionWhileCheckingDoesNotEnableMatching() async {
        let drive = WallpaperDrive()
        let probe = FileProbe(patience: 0.05, look: drive.look)
        await probe.refresh([photo])
        let (game, manager) = fixture(probe)
        manager.check()
        let consent = Task { await manager.match() }
        consent.cancel()
        #expect(await consent.value == false)
        #expect(!game.settings.wallpaperSync)
    }
}
