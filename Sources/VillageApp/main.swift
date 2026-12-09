import AppKit

MainActor.assumeIsolated {
    let demo = DemoOptions(environment: ProcessInfo.processInfo.environment)
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    if let path = demo.snapshotPath {
        DemoSnapshots.write(to: path, demo)   // off screen; never opens a window
        exit(0)
    }
    let delegate = AppDelegate(demo: demo)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
