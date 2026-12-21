import AppKit
import VillageCore

MainActor.assumeIsolated {
    let environment = ProcessInfo.processInfo.environment
    #if DV_RELEASE
    let demo = DemoOptions()
    #else
    let demo = DemoOptions(environment: environment)
    #endif
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    #if !DV_RELEASE
    if drawPictures(environment, demo) { exit(0) }   // off screen; never opens a window
    #endif
    // Before anything is read. A made-up village has no save.
    var lock: SaveLock?
    if demo.village == nil {
        switch SaveLock.take(in: AppDelegate.saveDirectory) {
        case .mine(let mine): lock = mine
        case .taken: exit(0)
        case .unavailable: if anotherCopyCameFirst() { exit(0) }
        }
    }
    let delegate = AppDelegate(demo: demo)
    app.delegate = delegate
    withExtendedLifetime((delegate, lock)) { app.run() }
}

/// For a save folder that cannot be locked: any other copy counts, also one with a save of its own. Only copies of
/// this user count: macOS does not list those of others.
private func anotherCopyCameFirst() -> Bool {
    guard let id = Bundle.main.bundleIdentifier else { return false }
    let me = NSRunningApplication.current
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        .filter { $0.processIdentifier != me.processIdentifier && !$0.isTerminated }
    func copy(_ app: NSRunningApplication) -> RunningCopy { RunningCopy(pid: app.processIdentifier, launched: app.launchDate) }
    return Launch.makesWay(copy(me), others: others.map(copy))
}

#if !DV_RELEASE
/// Whether any were asked for.
@MainActor
private func drawPictures(_ environment: [String: String], _ demo: DemoOptions) -> Bool {
    var drew = false
    #if DEBUG
    if let prefix = environment["DV_UI_SNAPSHOT"], !prefix.isEmpty {
        UISnapshots.write(to: prefix)
        drew = true
    }
    #endif
    if let path = demo.snapshotPath {
        DemoSnapshots.write(to: path, demo)
        drew = true
    }
    return drew
}
#endif
