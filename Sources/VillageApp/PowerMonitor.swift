import AppKit
import IOKit.ps
import VillageCore

/// Tracks the frame rate allowed by Low Power Mode and the power source, while running.
@MainActor
final class PowerMonitor: NSObject {
    private(set) var framesPerSecond = PowerMonitor.currentFPS()
    var onChange: ((Int) -> Void)?
    private var source: CFRunLoopSource?

    func start() {
        guard source == nil else { return }
        NotificationCenter.default.addObserver(
            self, selector: #selector(powerStateChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)

        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.refresh() }   // the source is on the main run loop
        }
        if let created = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), created, .commonModes)
            source = created
        }
        refresh()
    }

    /// Must run before the monitor is released: the run loop source does not retain it.
    func stop() {
        NotificationCenter.default.removeObserver(self)
        if let source { CFRunLoopSourceInvalidate(source) }
        source = nil
    }

    /// Posted on an arbitrary thread.
    @objc nonisolated private func powerStateChanged() {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    private func refresh() {
        let fps = PowerMonitor.currentFPS()
        guard fps != framesPerSecond else { return }
        framesPerSecond = fps
        onChange?(fps)
    }

    private static func currentFPS() -> Int {
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        return FramePolicy.framesPerSecond(
            lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            onBattery: providing == kIOPSBatteryPowerValue)
    }
}
