import Testing
@testable import VillageCore

@Suite struct GuideTests {
    private func closing(quitting: Bool = false, shownBefore: Bool = false, hasAccess: Bool = true,
                         wantsLogin: Bool = true, loginIsOn: Bool = false) -> GuideOutcome {
        GuideOutcome(quitting: quitting, shownBefore: shownBefore, hasAccess: hasAccess,
                     wantsLogin: wantsLogin, loginIsOn: loginIsOn)
    }

    /// However it is closed. The wallpaper has a question of its own.
    @Test func closingCountsAndLeadsToTheWallpaperQuestion() {
        let out = closing()
        #expect(out.finished)
        #expect(out.asksAboutWallpaper)
        #expect(out.setLogin == true)
    }

    @Test func withoutAccessTheQuestionWaits() {
        let out = closing(hasAccess: false)
        #expect(out.finished)
        #expect(!out.asksAboutWallpaper)
        #expect(out.setLogin == true)
    }

    /// macOS may quit the app to give it permission; then the guide has to come back.
    @Test func quittingDoesNotCount() {
        for wants in [true, false] {
            for access in [true, false] {
                #expect(closing(quitting: true, hasAccess: access, wantsLogin: wants, loginIsOn: !wants) == .nothing)
            }
        }
    }

    @Test func seeingItAgainChangesNothing() {
        for quitting in [true, false] {
            #expect(closing(quitting: quitting, shownBefore: true) == .nothing)
            #expect(closing(quitting: quitting, shownBefore: true, wantsLogin: false, loginIsOn: true) == .nothing)
        }
    }

    @Test func loginIsOnlySetWhenItDiffers() {
        #expect(closing(wantsLogin: true, loginIsOn: false).setLogin == true)
        #expect(closing(wantsLogin: true, loginIsOn: true).setLogin == nil)
        #expect(closing(wantsLogin: false, loginIsOn: true).setLogin == false)
        #expect(closing(wantsLogin: false, loginIsOn: false).setLogin == nil)
    }
}
