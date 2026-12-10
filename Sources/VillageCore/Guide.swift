/// What leaving the first-run guide leads to.
public struct GuideOutcome: Equatable, Sendable {
    public enum Exit: Sendable {
        /// With the button at the end.
        case started
        /// "Later", or closing the window.
        case closed
        /// The app quits. macOS may do that to give it permission, so the guide has to come back.
        case quit
    }

    /// The guide has been seen and will not come back by itself.
    public var finished: Bool
    /// The choice about the wallpaper, if the guide showed one, has been made.
    public var answersWallpaper: Bool
    /// Start at login from now on, or no longer; nil leaves it as it is.
    public var setLogin: Bool?

    public static let nothing = GuideOutcome(finished: false, answersWallpaper: false, setLogin: nil)

    public init(finished: Bool, answersWallpaper: Bool, setLogin: Bool?) {
        self.finished = finished
        self.answersWallpaper = answersWallpaper
        self.setLogin = setLogin
    }

    /// `shownBefore`: the user has asked to see the guide again.
    public init(_ exit: Exit, shownBefore: Bool, wantsLogin: Bool, loginIsOn: Bool) {
        guard exit != .quit, !shownBefore else { self = .nothing; return }
        self.init(finished: true, answersWallpaper: exit == .started, setLogin: wantsLogin == loginIsOn ? nil : wantsLogin)
    }
}
