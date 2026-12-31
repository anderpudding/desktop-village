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
    var registration: SaveLock?
    if demo.village == nil {
        switch SaveLock.take(in: AppDelegate.saveDirectory) {
        case .mine(let mine):
            lock = mine
            registration = SaveLock.registerProcess()
        case .taken: exit(0)
        case .unavailable: break
        }
        if anotherCopyCameFirst(locksItsSave: lock != nil) { exit(0) }
    }
    let delegate = AppDelegate(demo: demo)
    app.delegate = delegate
    withExtendedLifetime((delegate, lock, registration)) { app.run() }
}

/// A save lock cannot rule out an older version, which never locked its save. With no save lock of our own,
/// every other copy counts. Only copies of this user count: macOS does not list those of others.
private func anotherCopyCameFirst(locksItsSave: Bool) -> Bool {
    guard let id = Bundle.main.bundleIdentifier else { return false }
    let me = NSRunningApplication.current
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        .filter { $0.processIdentifier != me.processIdentifier && !$0.isTerminated }
    let current = RunningCopy(pid: me.processIdentifier, launched: me.launchDate, locksItsSave: locksItsSave)
    let copies = others.map {
        RunningCopy(pid: $0.processIdentifier, launched: $0.launchDate,
                    locksItsSave: SaveLock.processLocksItsSave($0.processIdentifier))
    }
    return Launch.makesWay(current, others: copies)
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
    if let folder = environment["DV_DEMO_SITE_EXPORT"], !folder.isEmpty {
        do { try SiteExport.write(to: URL(fileURLWithPath: folder, isDirectory: true)) } catch {
            print("cannot write \(folder): \(error)")
            exit(1)
        }
        drew = true
    }
    return drew
}
#endif
