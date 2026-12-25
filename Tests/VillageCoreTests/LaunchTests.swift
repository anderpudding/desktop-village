import Foundation
import Testing
@testable import VillageCore

@Suite struct LaunchTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func copy(_ pid: Int32, _ secondsLater: TimeInterval?, locked: Bool = false) -> RunningCopy {
        RunningCopy(pid: pid, launched: secondsLater.map { now.addingTimeInterval($0) }, locksItsSave: locked)
    }

    @Test func alone() {
        #expect(!Launch.makesWay(copy(10, 0), others: []))
        #expect(!Launch.makesWay(copy(10, nil), others: []))
    }

    @Test func theNewerCopyMakesWay() {
        #expect(Launch.makesWay(copy(20, 60), others: [copy(10, 0)]))
        #expect(Launch.makesWay(copy(5, 60), others: [copy(10, 0)]))        // process numbers start over some day
        #expect(Launch.makesWay(copy(20, 60), others: [copy(10, nil)]))
        #expect(Launch.makesWay(copy(20, nil), others: [copy(10, 0)]))
        #expect(Launch.makesWay(copy(20, 60), others: [copy(30, 61), copy(10, 0)]))
    }

    /// The one that is just starting is the newer one, even where the clock has been set back.
    @Test func theClockMaySaySomethingElse() {
        #expect(Launch.makesWay(copy(20, 0), others: [copy(10, 3600)]))
    }

    /// Both look for the other one, but they must not both quit.
    @Test func ofTwoStartingAtOnceOneStays() {
        for (a, b) in [(copy(10, 0), copy(20, 0.5)), (copy(20, 0), copy(10, 0.5)), (copy(10, 0), copy(20, 0))] {
            #expect(Launch.makesWay(a, others: [b]) != Launch.makesWay(b, others: [a]))
        }
        #expect(!Launch.makesWay(copy(20, 0), others: [copy(10, 0.5)]))
    }

    @Test func aLockedSaveStillMakesWayForAnOlderVersion() {
        #expect(Launch.makesWay(copy(20, 60, locked: true), others: [copy(10, 0)]))
        #expect(Launch.makesWay(copy(20, 60, locked: true), others: [copy(10, nil)]))
        #expect(Launch.makesWay(copy(20, 60, locked: true),
                              others: [copy(30, 0, locked: true), copy(10, 0)]))
    }

    @Test func independentLockedSavesDoNotBlockOneAnother() {
        #expect(!Launch.makesWay(copy(20, 60, locked: true), others: [copy(10, 0, locked: true)]))
        #expect(!Launch.makesWay(copy(10, nil, locked: true), others: [copy(20, nil, locked: true)]))
    }

    @Test func anUnavailableSaveLockStillChecksEveryCopy() {
        #expect(Launch.makesWay(copy(20, 60), others: [copy(10, 0, locked: true)]))
    }

    #if DV_RELEASE
    @Test func aReleaseKnowsNoDevelopmentRuns() {
        #expect(DevelopmentRun(environment: ["DV_DATA_DIR": "/tmp/x", "DV_DEMO": "1"]) == DevelopmentRun(environment: [:]))
    }
    #endif

    @Test(arguments: [
        ("/Applications/DesktopVillage.app", true), ("/Applications/Games/DesktopVillage.app", true),
        ("/Users/x/Applications/DesktopVillage.app", true), ("/applications/DesktopVillage.app/", true),
        ("/Volumes/DesktopVillage/DesktopVillage.app", false), ("/Users/x/Downloads/DesktopVillage.app", false),
        ("/private/var/folders/a/T/AppTranslocation/B/d/DesktopVillage.app", false),
        ("/Users/y/Applications/DesktopVillage.app", false), ("/ApplicationsOld/DesktopVillage.app", false),
        ("/Applications/../Users/x/DesktopVillage.app", false), ("/Users/x/Desktop/Applications/DesktopVillage.app", false),
    ])
    func whereTheAppBelongs(path: String, expected: Bool) {
        #expect(Launch.isInstalled(URL(fileURLWithPath: path, isDirectory: true),
                                   home: URL(fileURLWithPath: "/Users/x", isDirectory: true)) == expected)
    }
}
