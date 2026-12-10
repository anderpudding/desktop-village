import Testing
@testable import VillageCore

@Suite struct GuideTests {
    private func leaving(_ exit: GuideOutcome.Exit, shownBefore: Bool = false,
                         wantsLogin: Bool = true, loginIsOn: Bool = false) -> GuideOutcome {
        GuideOutcome(exit, shownBefore: shownBefore, wantsLogin: wantsLogin, loginIsOn: loginIsOn)
    }

    @Test func startingCounts() {
        let out = leaving(.started)
        #expect(out.finished)
        #expect(out.answersWallpaper)
        #expect(out.setLogin == true)
    }

    /// "Later" and closing the window: the village may start, but nobody said yes to a new wallpaper.
    @Test func closingCountsButDoesNotAnswerForTheWallpaper() {
        let out = leaving(.closed)
        #expect(out.finished)
        #expect(!out.answersWallpaper)
        #expect(out.setLogin == true)
    }

    /// macOS may quit the app to give it permission; then the guide has to come back.
    @Test func quittingDoesNotCount() {
        for wants in [true, false] {
            #expect(leaving(.quit, wantsLogin: wants, loginIsOn: !wants) == .nothing)
        }
    }

    @Test(arguments: [GuideOutcome.Exit.started, .closed, .quit])
    func seeingItAgainChangesNothing(exit: GuideOutcome.Exit) {
        #expect(leaving(exit, shownBefore: true) == .nothing)
        #expect(leaving(exit, shownBefore: true, wantsLogin: false, loginIsOn: true) == .nothing)
    }

    @Test func loginIsOnlySetWhenItDiffers() {
        #expect(leaving(.started, wantsLogin: true, loginIsOn: false).setLogin == true)
        #expect(leaving(.started, wantsLogin: true, loginIsOn: true).setLogin == nil)
        #expect(leaving(.started, wantsLogin: false, loginIsOn: true).setLogin == false)
        #expect(leaving(.closed, wantsLogin: false, loginIsOn: false).setLogin == nil)
    }
}
