// DVSpike — throwaway platform verification spike (Task 2).
//
//   DVSpike trash                 watch ~/.Trash (polls for Full Disk Access every 5 s)
//   DVSpike window [seconds] [fps] [all|main|<index>] [sk|ca]
//                                 desktop-level, click-through SpriteKit window (default: every screen, 30 fps)
//   DVSpike wallpaper set <png>   record per-screen wallpaper to /tmp/dv-orig.json, then set <png>
//   DVSpike wallpaper restore     restore from /tmp/dv-orig.json
//   DVSpike wallpaper show        print current per-screen wallpaper URL/options
//   DVSpike wininfo               print window-server layers (desktop / icons / DVSpike windows)
//
// Run it from the bundle via `open` so TCC treats DVSpike.app (not the terminal) as responsible:
//   open -n build/DVSpike.app --stdout out.log --stderr err.log --args trash

import AppKit
import CoreServices
import SpriteKit
import VillageCore

setvbuf(stdout, nil, _IOLBF, 0)

private let stampFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss.SSS"
    return f
}()

func log(_ message: String) {
    print("[\(stampFormatter.string(from: Date()))] \(message)")
}

// MARK: - trash

final class TrashWatcher {
    let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
    private var known: Set<String> = []
    private var stream: FSEventStreamRef?

    func start() {
        log("trash: watching \(trashURL.path)")
        checkPermission()
    }

    private func listTrash() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: trashURL.path)
    }

    private func checkPermission() {
        do {
            let names = try listTrash()
            known = Set(names)
            log("trash: permission OK (\(names.count) existing items) — starting FSEvents stream")
            startStream()
        } catch {
            let ns = error as NSError
            log("trash: NO PERMISSION (\(ns.domain) \(ns.code)) — rechecking in 5 s")
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.checkPermission() }
        }
    }

    private func startStream() {
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        let callback: FSEventStreamCallback = { _, info, count, _, _, _ in
            guard let info else { return }
            let watcher = Unmanaged<TrashWatcher>.fromOpaque(info).takeUnretainedValue()
            watcher.handleEvents(count: count)
        }
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagUseCFTypes
        )
        guard let s = FSEventStreamCreate(
            kCFAllocatorDefault, callback, &context,
            [trashURL.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.3, flags
        ) else {
            log("trash: FSEventStreamCreate failed")
            return
        }
        FSEventStreamSetDispatchQueue(s, DispatchQueue.main)
        if FSEventStreamStart(s) {
            stream = s
            log("trash: stream started")
        } else {
            log("trash: FSEventStreamStart failed")
        }
    }

    private func handleEvents(count: Int) {
        guard let names = try? listTrash() else {
            log("trash: \(count) event(s) but listing failed")
            return
        }
        let current = Set(names)
        let added = current.subtracting(known).sorted()
        let removedCount = known.subtracting(current).count
        known = current
        log("trash: \(count) event(s) → \(added.count) new, \(removedCount) removed")
        for name in added { describe(name) }
    }

    private func describe(_ name: String) {
        let url = trashURL.appendingPathComponent(name)
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .fileSizeKey, .creationDateKey]
        let values = try? url.resourceValues(forKeys: keys)
        let isDir = values?.isDirectory ?? false
        let ext = url.pathExtension.isEmpty ? "-" : url.pathExtension
        let created = values?.creationDate.map { ISO8601DateFormatter().string(from: $0) } ?? "?"
        if isDir {
            var total = 0
            var items = 0
            if let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
                for case let child as URL in e {
                    items += 1
                    total += (try? child.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                }
            }
            log("  NEW folder name=\(name) ext=\(ext) items=\(items) bytes=\(total) created=\(created)")
        } else {
            log("  NEW file   name=\(name) ext=\(ext) bytes=\(values?.fileSize ?? -1) created=\(created)")
        }
    }
}

// MARK: - window

final class SpikeScene: SKScene {
    private let box = SKSpriteNode(color: .systemYellow, size: CGSize(width: 96, height: 96))
    private var velocity = CGVector(dx: 260, dy: 190)
    private var last: TimeInterval = 0

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(calibratedRed: 0.13, green: 0.33, blue: 0.22, alpha: 1)
        box.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(box)
        let label = SKLabelNode(text: "DVSpike window — desktop level, click-through")
        label.fontName = "Menlo-Bold"
        label.fontSize = 28
        label.fontColor = .white
        label.position = CGPoint(x: size.width / 2, y: 60)
        addChild(label)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = last == 0 ? 0 : min(currentTime - last, 0.1)
        last = currentTime
        var p = box.position
        p.x += velocity.dx * dt
        p.y += velocity.dy * dt
        let half = box.size.width / 2
        if p.x < half || p.x > size.width - half { velocity.dx = -velocity.dx; p.x = max(half, min(size.width - half, p.x)) }
        if p.y < half || p.y > size.height - half { velocity.dy = -velocity.dy; p.y = max(half, min(size.height - half, p.y)) }
        box.position = p
    }
}

/// Comparison renderer: plain layer-backed view, sublayer moved by an app-driven timer.
final class CASpikeView: NSView {
    private let box = CALayer()
    private var velocity = CGVector(dx: 260, dy: 190)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedRed: 0.13, green: 0.33, blue: 0.22, alpha: 1).cgColor
        box.backgroundColor = NSColor.systemYellow.cgColor
        box.frame = CGRect(x: frame.width / 2, y: frame.height / 2, width: 96, height: 96)
        layer?.addSublayer(box)
    }

    required init?(coder: NSCoder) { fatalError() }

    func step(_ dt: Double) {
        var p = box.position
        p.x += velocity.dx * dt
        p.y += velocity.dy * dt
        if p.x < 48 || p.x > bounds.width - 48 { velocity.dx = -velocity.dx }
        if p.y < 48 || p.y > bounds.height - 48 { velocity.dy = -velocity.dy }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        box.position = p
        CATransaction.commit()
    }
}

final class WindowSpike: NSObject, NSApplicationDelegate {
    private var windows: [NSWindow] = []
    let seconds: Double?
    let fps: Int
    let screenSelector: String

    let renderer: String
    private var caViews: [CASpikeView] = []
    private var tick: Timer?

    init(seconds: Double?, fps: Int, screenSelector: String, renderer: String) {
        self.seconds = seconds
        self.fps = fps
        self.screenSelector = screenSelector
        self.renderer = renderer
    }

    private func selectedScreens() -> [NSScreen] {
        switch screenSelector {
        case "all": return NSScreen.screens
        case "main": return NSScreen.main.map { [$0] } ?? []
        default:
            let all = NSScreen.screens
            guard let i = Int(screenSelector), all.indices.contains(i) else { return all }
            return [all[i]]
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        for screen in selectedScreens() {
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = level
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.isOpaque = true
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            if renderer == "ca" {
                let view = CASpikeView(frame: NSRect(origin: .zero, size: screen.frame.size))
                window.contentView = view
                caViews.append(view)
            } else {
                let view = SKView(frame: NSRect(origin: .zero, size: screen.frame.size))
                view.preferredFramesPerSecond = fps
                view.ignoresSiblingOrder = true
                window.contentView = view
                view.presentScene(SpikeScene(size: screen.frame.size))
            }
            window.orderFrontRegardless()
            windows.append(window)
            log("window: #\(window.windowNumber) screen=\(screen.localizedName) frame=\(screen.frame) scale=\(screen.backingScaleFactor) fps=\(fps) level=\(window.level.rawValue) ignoresMouseEvents=\(window.ignoresMouseEvents)")
        }
        if renderer == "ca" {
            let views = caViews
            tick = Timer.scheduledTimer(withTimeInterval: 1.0 / Double(fps), repeats: true) { _ in
                for v in views { v.step(1.0 / Double(self.fps)) }
            }
        }
        log("window: renderer=\(renderer) pid=\(getpid()) desktopWindow=\(CGWindowLevelForKey(.desktopWindow)) desktopIconWindow=\(CGWindowLevelForKey(.desktopIconWindow))")
        if let seconds {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                log("window: \(seconds) s elapsed — exiting")
                NSApp.terminate(nil)
            }
        }
    }
}

// MARK: - wallpaper

let origPath = "/tmp/dv-orig.json"

struct WallpaperEntry: Codable {
    var screenNumber: UInt32
    var screenName: String
    var url: String?
    var scaling: UInt?
    var allowClipping: Bool?
    var fillRGBA: [Double]?
}

func screenNumber(_ screen: NSScreen) -> UInt32 {
    (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
}

func currentWallpaper() -> [WallpaperEntry] {
    NSScreen.screens.map { screen in
        let opts = NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
        var fill: [Double]?
        if let c = (opts[.fillColor] as? NSColor)?.usingColorSpace(.sRGB) {
            fill = [c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent].map(Double.init)
        }
        return WallpaperEntry(
            screenNumber: screenNumber(screen),
            screenName: screen.localizedName,
            url: NSWorkspace.shared.desktopImageURL(for: screen)?.absoluteString,
            scaling: (opts[.imageScaling] as? NSNumber)?.uintValue,
            allowClipping: (opts[.allowClipping] as? NSNumber)?.boolValue,
            fillRGBA: fill
        )
    }
}

func printWallpaper(_ entries: [WallpaperEntry]) {
    for e in entries {
        log("wallpaper: screen=\(e.screenNumber) \(e.screenName) url=\(e.url ?? "nil") scaling=\(e.scaling.map(String.init) ?? "-") clip=\(e.allowClipping.map(String.init) ?? "-")")
    }
}

func options(from e: WallpaperEntry) -> [NSWorkspace.DesktopImageOptionKey: Any] {
    var o: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
    if let s = e.scaling { o[.imageScaling] = NSNumber(value: s) }
    if let c = e.allowClipping { o[.allowClipping] = NSNumber(value: c) }
    if let f = e.fillRGBA, f.count == 4 {
        o[.fillColor] = NSColor(srgbRed: f[0], green: f[1], blue: f[2], alpha: f[3])
    }
    return o
}

func wallpaperSet(_ path: String) -> Int32 {
    let image = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: image.path) else {
        log("wallpaper: no such file \(image.path)")
        return 1
    }
    if FileManager.default.fileExists(atPath: origPath) {
        log("wallpaper: \(origPath) already exists — keeping it (original not overwritten)")
    } else {
        let entries = currentWallpaper()
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: URL(fileURLWithPath: origPath))
            log("wallpaper: recorded \(entries.count) screen(s) to \(origPath)")
            printWallpaper(entries)
        } catch {
            log("wallpaper: could not record original: \(error) — aborting")
            return 1
        }
    }
    var failed = false
    for screen in NSScreen.screens {
        do {
            try NSWorkspace.shared.setDesktopImageURL(
                image, for: screen,
                options: [.imageScaling: NSNumber(value: NSImageScaling.scaleProportionallyUpOrDown.rawValue),
                          .allowClipping: NSNumber(value: true)]
            )
        } catch {
            failed = true
            log("wallpaper: set failed on \(screen.localizedName): \(error)")
        }
    }
    printWallpaper(currentWallpaper())
    return failed ? 1 : 0
}

func wallpaperRestore() -> Int32 {
    guard let data = FileManager.default.contents(atPath: origPath),
          let entries = try? JSONDecoder().decode([WallpaperEntry].self, from: data) else {
        log("wallpaper: nothing to restore (\(origPath) missing or unreadable)")
        return 1
    }
    var failed = false
    for screen in NSScreen.screens {
        let number = screenNumber(screen)
        guard let e = entries.first(where: { $0.screenNumber == number })
                ?? entries.first(where: { $0.screenName == screen.localizedName }),
              let s = e.url, let url = URL(string: s) else {
            log("wallpaper: no recorded entry for \(screen.localizedName)")
            failed = true
            continue
        }
        do {
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options(from: e))
        } catch {
            failed = true
            log("wallpaper: restore failed on \(screen.localizedName): \(error)")
        }
    }
    let now = currentWallpaper()
    printWallpaper(now)
    let matches = now.allSatisfy { cur in entries.first(where: { $0.screenNumber == cur.screenNumber })?.url == cur.url }
    log("wallpaper: restored URLs match recorded: \(matches)")
    if matches && !failed { try? FileManager.default.removeItem(atPath: origPath) }
    return (matches && !failed) ? 0 : 1
}

// MARK: - wininfo

func windowInfo() {
    log("wininfo: desktopWindow=\(CGWindowLevelForKey(.desktopWindow)) desktopIconWindow=\(CGWindowLevelForKey(.desktopIconWindow))")
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let interesting: Set<String> = ["DVSpike", "Finder", "Dock", "WallpaperAgent", "Wallpaper", "WindowManager"]
    for w in list {
        let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        guard interesting.contains(owner) || layer < 0 else { continue }
        let bounds = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let pid = w[kCGWindowOwnerPID as String] as? Int ?? 0
        let number = w[kCGWindowNumber as String] as? Int ?? 0
        let b = "\(bounds["X"] ?? 0),\(bounds["Y"] ?? 0) \(bounds["Width"] ?? 0)x\(bounds["Height"] ?? 0)"
        print("  layer=\(layer) owner=\(owner) pid=\(pid) win=\(number) bounds=\(b)")
    }
}

// MARK: - main

func usage() -> Never {
    print("usage: DVSpike trash | window [seconds] [fps] [all|main|<index>] [sk|ca] | wallpaper set <png> | wallpaper restore | wallpaper show | wininfo")
    exit(2)
}

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "trash":
    let watcher = TrashWatcher()
    watcher.start()
    withExtendedLifetime(watcher) { dispatchMain() }
case "window":
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = WindowSpike(
        seconds: args.count > 1 ? Double(args[1]) : nil,
        fps: args.count > 2 ? (Int(args[2]) ?? 30) : 30,
        screenSelector: args.count > 3 ? args[3] : "all",
        renderer: args.count > 4 ? args[4] : "sk"
    )
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
case "wallpaper":
    switch args.dropFirst().first {
    case "set":
        guard args.count > 2 else { usage() }
        exit(wallpaperSet(args[2]))
    case "restore":
        exit(wallpaperRestore())
    case "show":
        printWallpaper(currentWallpaper())
    default:
        usage()
    }
case "wininfo":
    windowInfo()
default:
    usage()
}
