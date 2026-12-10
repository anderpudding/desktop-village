import AppKit
import SwiftUI
import VillageCore

/// A checkbox that takes the click which also brings the app forward. Normally that click is lost, and the user
/// may not notice that nothing has changed.
struct FirstClickCheckbox: NSViewRepresentable {
    let title: String
    @Binding var isOn: Bool

    func makeNSView(context: Context) -> NSButton {
        let button = Checkbox(checkboxWithTitle: title, target: context.coordinator, action: #selector(Coordinator.clicked))
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.isOn = $isOn
        button.state = isOn ? .on : .off
    }

    func makeCoordinator() -> Coordinator { Coordinator(isOn: $isOn) }

    @MainActor
    final class Coordinator: NSObject {
        var isOn: Binding<Bool>

        init(isOn: Binding<Bool>) { self.isOn = isOn }

        @objc func clicked(_ button: NSButton) { isOn.wrappedValue = button.state == .on }
    }

    private final class Checkbox: NSButton {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}

/// A window with a question that must not be answered by accident. Clicks inside and keys do nothing until it
/// has been in front for a moment, least of all the click that brings it there.
class QuestionWindow: NSWindow {
    private var clicks = ClickGuard()

    override func becomeKey() {
        super.becomeKey()
        clicks.begin(at: ProcessInfo.processInfo.systemUptime)
        // The app can come forward without this window becoming key: it may have been that all along.
        NotificationCenter.default.addObserver(
            self, selector: #selector(appCameForward), name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    override func resignKey() {
        super.resignKey()
        clicks.end()
        NotificationCenter.default.removeObserver(self, name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func appCameForward() {
        clicks.begin(at: ProcessInfo.processInfo.systemUptime)
    }

    func bringForward() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown where contentLayoutRect.contains(event.locationInWindow), .keyDown:
            guard NSApp.isActive, isKeyWindow, clicks.allows(at: event.timestamp) else {
                return bringForward()
            }
        default: break
        }
        super.sendEvent(event)
    }
}
