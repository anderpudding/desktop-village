import AppKit
import CoreServices
import os
import VillageCore

/// Reports what is thrown away from the moment it starts; what is in the trash already never counts.
/// Looking through folders happens in the background, the callbacks on the main thread.
@MainActor
final class TrashWatcher {
    /// The trash can no longer be listed. The watcher is of no use until it is stopped and started again.
    var onLost: (() -> Void)?

    private let onItems: ([DeletedItem]) -> Void
    private var watch: Watch?
    private var observers: [NSObjectProtocol] = []

    init(onItems: @escaping ([DeletedItem]) -> Void) {
        self.onItems = onItems
    }

    /// When already started, only picks up volumes that have come or gone.
    func start() {
        guard let watch else {
            let new = Watch()
            new.report = { [weak self, weak new] report in
                guard let self, let new, self.watch === new else { return }   // stopped meanwhile
                switch report {
                case .items(let items): self.onItems(items)
                case .lost: self.onLost?()
                }
            }
            self.watch = new
            observeVolumes()
            new.refresh()
            return
        }
        watch.refresh()
    }

    func stop() {
        watch?.cancel()
        watch = nil
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }

    private func observeVolumes() {
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                // Forgetting a volume first means it starts over even if it is back before we look.
                let keys = [NSWorkspace.volumeURLUserInfoKey, NSWorkspace.oldVolumeURLUserInfoKey]
                let paths = keys.compactMap { (note.userInfo?[$0] as? URL)?.path }
                MainActor.assumeIsolated { self?.watch?.refresh(forgetting: paths) }
            })
        }
    }
}

/// One run of the watcher. Everything but `report` belongs to its queue.
private final class Watch: @unchecked Sendable {
    enum Report {
        case items([DeletedItem])
        case lost
    }

    /// Called on the main thread.
    @MainActor var report: ((Report) -> Void)?

    private static let log = Logger(subsystem: "dev.desktopvillage.app", category: "trash")
    private let queue = DispatchQueue(label: "dev.desktopvillage.trash", qos: .utility)
    private var ledger = TrashLedger()
    private var reports = ReportBuffer()
    private var streams: [String: FolderStream] = [:]   // by folder path
    private var due: Set<String> = []   // folder paths
    private var cancelled = false

    func refresh(forgetting volumes: [String] = []) {
        queue.async { [self] in
            guard !cancelled else { return }
            let folders = TrashAccess.trashURLs
            let current = Set(folders.map(\.path))
            let before = streams.count
            let isGone = { (path: String) in
                !current.contains(path) || volumes.contains { path.hasPrefix($0 + "/") }
            }
            for path in streams.keys where isGone(path) { drop(path) }
            ledger.forget(where: isGone)
            for folder in folders where streams[folder.path] == nil {
                // Listen first: whatever arrives after the first look is then sure to be noticed.
                let stream = FolderStream(folder, queue: queue) { [weak self] in self?.lookSoon(at: folder) }
                guard let stream else { continue }
                streams[folder.path] = stream
                look(at: folder)
            }
            if streams.count != before { Self.log.notice("watching \(self.streams.count) trash folder(s)") }
        }
    }

    func cancel() {
        queue.async { [self] in
            cancelled = true
            for path in Array(streams.keys) { drop(path) }
        }
    }

    private func drop(_ path: String) {
        streams.removeValue(forKey: path)?.cancel()
    }

    /// Emptying a big trash sends events far faster than it can be listed, so many share one look.
    private func lookSoon(at folder: URL) {
        guard due.insert(folder.path).inserted else { return }
        queue.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.due.remove(folder.path)
            self?.look(at: folder)
        }
    }

    private func look(at folder: URL) {
        guard !cancelled, streams[folder.path] != nil else { return }
        switch ledger.look(at: folder) {
        case .unreadable:
            drop(folder.path)   // any but the home trash is simply tried again at the next refresh
            if folder.path == TrashAccess.homeTrash.path { send(.lost) }
        case .added(let urls):
            for url in urls {
                let items = autoreleasepool { TrashScanner.readItems(at: url) }
                send(reports.add(items, at: ProcessInfo.processInfo.systemUptime))
            }
            send(reports.finish(at: ProcessInfo.processInfo.systemUptime))
        }
    }

    private func send(_ items: [DeletedItem]) {
        if !items.isEmpty { send(.items(items)) }
    }

    private func send(_ what: Report) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.report?(what) } }
    }
}

/// Calls `onEvent` on `queue` when something in a folder changes. The folder need not exist yet.
private final class FolderStream {
    private final class Handler {
        let call: () -> Void
        init(_ call: @escaping () -> Void) { self.call = call }
    }

    private var stream: FSEventStreamRef?

    init?(_ folder: URL, queue: DispatchQueue, onEvent: @escaping () -> Void) {
        // The stream owns the handler, so a late event never meets a handler that is gone.
        let handler = Unmanaged.passRetained(Handler(onEvent))
        var context = FSEventStreamContext(
            version: 0, info: handler.toOpaque(), retain: nil,
            release: { info in
                if let info { Unmanaged<Handler>.fromOpaque(info).release() }
            },
            copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            if let info { Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue().call() }
        }
        guard let made = FSEventStreamCreate(
            nil, callback, &context, [folder.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer)
        ) else {
            handler.release()
            return nil
        }
        FSEventStreamSetDispatchQueue(made, queue)
        guard FSEventStreamStart(made) else {
            FSEventStreamInvalidate(made)
            FSEventStreamRelease(made)
            return nil
        }
        stream = made
    }

    func cancel() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}
