import Foundation
import os
import Testing
import VillageCore
@testable import VillageApp

/// A drive that does not answer until it is told to.
private final class Drive: Sendable {
    let isBack = DispatchSemaphore(value: 0)
    private let count = OSAllocatedUnfairLock(initialState: 0)
    private let onMain = OSAllocatedUnfairLock(initialState: false)

    var looks: Int { count.withLock { $0 } }
    var wasOnMain: Bool { onMain.withLock { $0 } }

    @Sendable func look(_ url: URL) -> Bool {
        count.withLock { $0 += 1 }
        if Thread.isMainThread { onMain.withLock { $0 = true } }
        if url.path.hasPrefix("/Volumes/") { isBack.wait() }
        return !url.path.contains("gone")
    }
}

/// Fails the test rather than hanging the suite, should what it waits for never happen.
@MainActor
private func wait(until done: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let deadline = ContinuousClock.now + .seconds(60)
    while !done() {
        try #require(ContinuousClock.now < deadline, sourceLocation: sourceLocation)
        try await Task.sleep(for: .milliseconds(10))
    }
}

extension FileProbe {
    /// A refresh gives up after its patience, which a busy machine can exceed even for a file that is right there.
    func answered(_ url: URL) async throws {
        try await wait { !isPending(url) }
    }
}

@MainActor
@Suite struct FileProbeTests {
    private let here = URL(fileURLWithPath: "/Users/x/a.jpg", isDirectory: false)
    private let gone = URL(fileURLWithPath: "/Users/x/gone.jpg", isDirectory: false)
    private let far = URL(string: "file:///Volumes/nas/b.jpg")!

    @Test func answersAreThereOnceLookedFor() async {
        let drive = Drive(), probe = FileProbe(look: drive.look)
        #expect(!probe.exists(here) && !probe.knows([here]))
        await probe.refresh([here, gone])
        #expect(probe.exists(here) && !probe.exists(gone))
        #expect(probe.knows([here, gone]) && probe.knows([]) && !probe.knows([here, far]))
        #expect(!drive.wasOnMain)
    }

    /// The drive is gone: the app goes on, and takes the picture for missing until it hears otherwise.
    @Test func aDriveThatDoesNotAnswerHoldsNothingUp() async throws {
        let drive = Drive(), probe = FileProbe(patience: 0.1, look: drive.look)
        await probe.refresh([here, far])
        try await probe.answered(here)
        #expect(probe.exists(here) && !probe.exists(far) && probe.knows([far]))
        // Asked again, it is neither waited for nor looked at twice.
        // Its look may not have begun yet, and would then not be counted.
        try await wait { drive.looks >= 2 }
        let looks = drive.looks
        await probe.refresh([far])
        #expect(drive.looks == looks)
        // It is back.
        await withCheckedContinuation { late in
            probe.onRecovery = { late.resume() }
            drive.isBack.signal()
        }
        #expect(probe.exists(far))
        // The next look can time out too and recover again; the continuation is spent.
        probe.onRecovery = nil
        drive.isBack.signal()
        await probe.refresh([far])
        try await probe.answered(far)
        #expect(probe.exists(far) && drive.looks == looks + 1)
    }

    @Test func severalCanWaitForTheSameFile() async {
        let drive = Drive(), probe = FileProbe(patience: 60, look: drive.look)
        async let one: Void = probe.refresh([far])
        async let two: Void = probe.refresh([far, here])
        while drive.looks < 2 { await Task.yield() }
        drive.isBack.signal()
        _ = await (one, two)
        #expect(probe.exists(far) && probe.exists(here) && drive.looks == 2)
    }

    @Test func aTimedOutOriginalCanStillBeRestoredWhenItAnswers() async {
        let drive = Drive(), probe = FileProbe(patience: 0.05, look: drive.look)
        await probe.refresh([far])
        #expect(!probe.exists(far) && probe.isPending(far))
        let folder = URL(fileURLWithPath: "/tmp/dv-test-wallpapers", isDirectory: true)
        var settings = AppSettings()
        settings.answerWallpaper(sync: false)
        settings.originalWallpapers = ["A": far]
        settings.pendingWallpaperRestores = ["A"]
        func rules() -> WallpaperRules {
            WallpaperRules(displays: [DisplayWallpaper(key: "A", url: folder.appendingPathComponent("A-a.png"), isShown: true)],
                           settings: settings, development: DevelopmentRun(environment: [:]), agreed: [:],
                           ourFolders: [folder], fileExists: probe.exists, fileIsPending: probe.isPending)
        }
        var waiting = rules()
        #expect(waiting.nextRestore() == .nothing)
        settings = waiting.finishingRestore().settings
        #expect(settings.pendingWallpaperRestores == ["A"])
        await withCheckedContinuation { late in
            probe.onRecovery = { late.resume() }
            drive.isBack.signal()
        }
        #expect(probe.exists(far) && !probe.isPending(far))
        var back = rules()
        #expect(back.nextRestore() == .putBack("A", far))
    }

    @Test func aFolderIsNoPicture() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("a.png")
        #expect(!FileProbe.isFile(folder) && !FileProbe.isFile(file))
        try Data().write(to: file)
        #expect(FileProbe.isFile(file))
    }

    @Test func aMissingFileReportsRecoveryWhenItReappears() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png", isDirectory: false)
        defer { try? FileManager.default.removeItem(at: file) }
        let probe = FileProbe()
        var recoveries = 0
        probe.onRecovery = { recoveries += 1 }
        await probe.refresh([file])
        #expect(!probe.exists(file) && recoveries == 0)
        try Data().write(to: file)
        await probe.refresh([file])
        #expect(probe.exists(file) && recoveries == 1)
        await probe.refresh([file])
        #expect(recoveries == 1)   // an unchanged answer does not schedule more wallpaper work
    }
}
