import Testing
@testable import VillageCore

@Suite struct GuideTests {
    private func closing(quitting: Bool = false, shownBefore: Bool = false, byButton: Bool = true, hasAccess: Bool = true,
                         wantsLogin: Bool = true, loginIsOn: Bool = false) -> GuideOutcome {
        GuideOutcome(quitting: quitting, shownBefore: shownBefore, byButton: byButton, hasAccess: hasAccess,
                     wantsLogin: wantsLogin, loginIsOn: loginIsOn)
    }

    /// The wallpaper has a question of its own.
    @Test func closingCountsAndLeadsToTheWallpaperQuestion() {
        for byButton in [true, false] {
            let out = closing(byButton: byButton)
            #expect(out.finished)
            #expect(out.asksAboutWallpaper)
        }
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
        for wants in [true, false] {
            let out = closing(shownBefore: true, wantsLogin: wants, loginIsOn: !wants)
            #expect(!out.finished && out.setLogin == nil)
        }
    }

    /// The trash can be read now, which is what the question was waiting for.
    @Test func seeingItAgainCanLeadToTheWallpaperQuestion() {
        #expect(closing(shownBefore: true).asksAboutWallpaper)
        #expect(!closing(shownBefore: true, hasAccess: false).asksAboutWallpaper)
        #expect(closing(quitting: true, shownBefore: true) == .nothing)
    }

    @Test func theButtonsDoWhatTheBoxSaysAboutLogin() {
        #expect(closing(wantsLogin: true, loginIsOn: false).setLogin == true)
        #expect(closing(wantsLogin: true, loginIsOn: true).setLogin == nil)
        #expect(closing(wantsLogin: false, loginIsOn: true).setLogin == false)
        #expect(closing(wantsLogin: false, loginIsOn: false).setLogin == nil)
    }

    /// The red button or Esc: that is not a yes.
    @Test func dismissingLeavesLoginAlone() {
        for wants in [true, false] {
            for isOn in [true, false] {
                for access in [true, false] {
                    #expect(closing(byButton: false, hasAccess: access, wantsLogin: wants, loginIsOn: isOn).setLogin == nil)
                }
            }
        }
    }
}
