import AppKit
import os
import VillageCore

@MainActor
protocol FrameDriven: AnyObject {
    func tick(dt: Double)
}

/// One desktop-level, click-through window covering a screen, plus the timer that drives its scene.
/// The timer runs only while the window can be seen. Call `close()` before letting go of it.
@MainActor
final class DesktopWindowController: NSObject {
    nonisolated private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "window")

    let view: VillageView

    var framesPerSecond = FramePolicy.fullFPS {
        didSet {
            guard framesPerSecond != oldValue else { return }
            Self.log.notice("\(self.name, privacy: .public): \(oldValue) -> \(self.framesPerSecond) fps")
            if timer != nil { startTimer() }
        }
    }

    private let window: NSWindow
    private let name: String
    private var displayID: CGDirectDisplayID
    private var timer: DispatchSourceTimer?
    private var lastTick: CFTimeInterval = 0
    private var closed = false
    private var look: SceneLook?
    /// What was thrown away while nobody could see this screen.
    private var replay = ReplayQueue()

    /// The village shown here; nil when it is only scenery.
    var villageID: UUID? { look?.village?.id }

    var sky: SkyPhase? { look?.sky }

    init(screen: NSScreen, art: ArtProvider) {
        view = VillageView(logicalSize: FramePolicy.logicalSize(for: screen.frame.size),
                           pixelScale: FramePolicy.pixelScale(for: screen.frame.size), art: art)
        name = screen.displayKey
        displayID = screen.displayID

        window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.setFrame(screen.frame, display: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isOpaque = true
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.canHide = false   // Option-Command-H in another app must not hide the village
        view.frame = NSRect(origin: .zero, size: screen.frame.size)
        window.contentView = view
        super.init()

        NotificationCenter.default.addObserver(
            self, selector: #selector(occlusionChanged),
            name: NSWindow.didChangeOcclusionStateNotification, object: window)
        window.orderFrontRegardless()
        Self.log.notice("\(self.name, privacy: .public): opened #\(self.window.windowNumber) at \(NSStringFromRect(screen.frame), privacy: .public)")
        refreshRunState()
    }

    deinit {
        Self.log.notice("\(self.name, privacy: .public): released")
    }

    /// Follows the screen and shows `content` on it. Does nothing when nothing changed.
    func update(for screen: NSScreen, content: ScreenContent, villages: [Village], settings: AppSettings) {
        guard !closed else { return }
        updateFrame(for: screen)
        let new = SceneLook.resolve(
            content: content, villages: villages,
            skyMode: settings.skyMode, dockPlacement: settings.dockPlacement,
            frame: screen.frame, visibleFrame: screen.visibleFrame,
            date: Date(), calendar: .current)
        guard new != look else { return }
        if new.village?.id != villageID { replay = ReplayQueue() }
        look = new
        view.show(new)
        refreshRunState()
        Self.log.notice("\(self.name, privacy: .public): sky \(new.sky.rawValue, privacy: .public), village level \(new.village?.level ?? 0), inset \(Double(new.groundInset)) pt")
    }

    private func updateFrame(for screen: NSScreen) {
        displayID = screen.displayID
        if window.frame != screen.frame {
            window.setFrame(screen.frame, display: true)
            Self.log.notice("\(self.name, privacy: .public): moved to \(NSStringFromRect(screen.frame), privacy: .public)")
        }
    }

    /// Starts or stops the timer to match what can be seen now. Safe to call at any time.
    func refreshRunState() {
        guard !closed else { return }
        let visible = window.occlusionState.contains(.visible)
        let asleep = CGDisplayIsAsleep(displayID) != 0
        let run = FramePolicy.shouldRun(visible: visible, displayAsleep: asleep, hasVillage: villageID != nil,
                                       hasAmbientMotion:view.hasAmbientMotion)
        guard run != (timer != nil) else { return }
        Self.log.notice("\(self.name, privacy: .public): \(run ? "resume" : "pause", privacy: .public) (visible \(visible), display asleep \(asleep), \(self.framesPerSecond) fps)")
        guard run else { return stopTimer() }
        startTimer()
        let missed = replay.drain(now: Date()).flatMap { $0 }
        if !missed.isEmpty {
            Self.log.notice("\(self.name, privacy: .public): replaying \(missed.count) files")
            view.spawnDeletion(missed)
        }
    }

    /// Drops files into the village now, or once this screen can be seen again: a scene that is not being
    /// drawn must not fill up with files.
    func present(_ categories: [Category]) {
        refreshRunState()
        if timer != nil {
            view.spawnDeletion(categories)
        } else {
            replay.push(categories, at: Date())
        }
    }

    func close() {
        guard !closed else { return }
        closed = true
        stopTimer()
        NotificationCenter.default.removeObserver(self)
        window.contentView = nil
        window.close()
        Self.log.notice("\(self.name, privacy: .public): closed")
    }

    @objc private func occlusionChanged(_ notification: Notification) {
        refreshRunState()
    }

    private func startTimer() {
        stopTimer()
        lastTick = CACurrentMediaTime()
        let interval = 1.0 / Double(framesPerSecond)
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(3))
        t.setEventHandler { [weak self] in self?.fire() }
        t.resume()
        timer = t
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    private func fire() {
        let now = CACurrentMediaTime()
        let dt = FramePolicy.clampedDT(now - lastTick)
        lastTick = now
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        view.tick(dt: dt)
        CATransaction.commit()
    }
}
