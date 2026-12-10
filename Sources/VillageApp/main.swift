import AppKit

MainActor.assumeIsolated {
    #if DV_RELEASE
    let demo = DemoOptions()
    #else
    let demo = DemoOptions(environment: ProcessInfo.processInfo.environment)
    #endif
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    #if DEBUG
    if let prefix = ProcessInfo.processInfo.environment["DV_UI_SNAPSHOT"], !prefix.isEmpty {
        UISnapshots.write(to: prefix)
        exit(0)
    }
    #endif
    #if !DV_RELEASE
    if let path = demo.snapshotPath {
        DemoSnapshots.write(to: path, demo)   // off screen; never opens a window
        exit(0)
    }
    #endif
    let delegate = AppDelegate(demo: demo)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
