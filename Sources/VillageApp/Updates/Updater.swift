import AppKit
import Combine
import Sparkle
import VillageCore

/// Looks for new versions of the app. Without a feed, as in every development build, it does nothing at all:
/// Sparkle is not even created, so nothing touches the network.
@MainActor
final class Updater: NSObject, ObservableObject {
    /// A version found when nobody had asked for one: the menu mentions it, and no window disturbs the user.
    @Published private(set) var waitingVersion: String?
    /// Called when the user is done with what the updater had to show.
    var onFinished: (() -> Void)?

    private let feed: UpdateFeed?
    private var sparkle: SPUStandardUpdaterController?

    init(feed: UpdateFeed?) {
        self.feed = feed
    }

    /// As the app's own Info.plist says (see scripts/bundle.sh).
    convenience override init() {
        let info = Bundle.main
        self.init(feed: UpdateFeed(feed: info.object(forInfoDictionaryKey: "SUFeedURL") as? String,
                                   key: info.object(forInfoDictionaryKey: "SUPublicEDKey") as? String))
    }

    var isOn: Bool { feed != nil }

    /// From now on, also looks for updates by itself. Call when the app has finished launching.
    func start() {
        guard isOn, sparkle == nil else { return }
        sparkle = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
    }

    @objc func checkForUpdates() {
        comeForward()
        sparkle?.checkForUpdates(nil)
    }

    /// The app hides when its last window closes, and Sparkle's windows would stay hidden with it.
    private func comeForward() {
        NSApp.unhideWithoutActivation()
    }
}

extension Updater: SPUUpdaterDelegate {
    /// Otherwise an address left in the user defaults would win over the one that was checked.
    func feedURLString(for updater: SPUUpdater) -> String? {
        feed?.url.absoluteString
    }
}

extension Updater: @preconcurrency SPUStandardUserDriverDelegate {   // always called on the main thread
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Otherwise the window would open behind the app that the user is in.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        if handleShowingUpdate { comeForward() } else { waitingVersion = update.displayVersionString }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        waitingVersion = nil
    }

    func standardUserDriverWillFinishUpdateSession() {
        waitingVersion = nil
        onFinished?()
    }
}

#if DEBUG
extension Updater {
    /// For looking at the menu.
    func pretend(waitingVersion: String) { self.waitingVersion = waitingVersion }
}
#endif
