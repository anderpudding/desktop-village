import Foundation

/// What closing the first-run guide leads to.
public struct GuideOutcome: Equatable, Sendable {
    /// The guide has been seen and will not come back by itself.
    public var finished: Bool
    /// The question about the wallpaper comes next, unless it has been asked before.
    public var asksAboutWallpaper: Bool
    /// Start at login from now on, or no longer; nil leaves it as it is.
    public var setLogin: Bool?

    public static let nothing = GuideOutcome(finished: false, asksAboutWallpaper: false, setLogin: nil)

    private init(finished: Bool, asksAboutWallpaper: Bool, setLogin: Bool?) {
        self.finished = finished
        self.asksAboutWallpaper = asksAboutWallpaper
        self.setLogin = setLogin
    }

    /// `quitting`: macOS may quit the app to give it permission, so the guide has to come back.
    /// `shownBefore`: the user has asked to see the guide again.
    /// `byButton`: with one of its own buttons. Otherwise the window was merely closed, which is no answer to anything.
    public init(quitting: Bool, shownBefore: Bool, byButton: Bool, hasAccess: Bool, wantsLogin: Bool, loginIsOn: Bool) {
        guard !quitting else { self = .nothing; return }
        self.init(finished: !shownBefore, asksAboutWallpaper: hasAccess,
                  setLogin: shownBefore || !byButton || wantsLogin == loginIsOn ? nil : wantsLogin)
    }
}

/// For a question that must not be answered by accident: lets clicks count only a moment after they could have
/// been meant for it. Times are those of events, in seconds.
public struct ClickGuard: Sendable {
    private let delay: TimeInterval
    private var start: TimeInterval?

    public init(delay: TimeInterval = 1) {
        self.delay = delay
    }

    /// The question is in front now.
    public mutating func begin(at time: TimeInterval) {
        start = time
    }

    public mutating func end() {
        start = nil
    }

    public func allows(at time: TimeInterval) -> Bool {
        start.map { time - $0 >= delay } ?? false
    }
}
