import Foundation

/// The app as it runs, once or more often.
public struct RunningCopy: Equatable, Sendable {
    public var pid: Int32
    /// Nil when macOS does not say.
    public var launched: Date?
    /// True only while this copy holds a lock on its save folder.
    public var locksItsSave: Bool

    public init(pid: Int32, launched: Date?, locksItsSave: Bool = false) {
        self.pid = pid
        self.launched = launched
        self.locksItsSave = locksItsSave
    }
}

/// What has to be decided before the app may start.
public enum Launch {
    /// Whether `me`, just starting, has to quit. Two copies at once would overwrite each other's save.
    public static func makesWay(_ me: RunningCopy, others: [RunningCopy]) -> Bool {
        others.contains { other in
            // Both have locks, and ours was acquired, so they must use different save folders.
            // Older versions have no lock and must still be checked during the transition.
            if me.locksItsSave && other.locksItsSave { return false }
            // Whoever is starting now is the newer one, unless they are starting together.
            guard let mine = me.launched, let theirs = other.launched, abs(mine.timeIntervalSince(theirs)) < 5 else { return true }
            return (theirs, other.pid) < (mine, me.pid)
        }
    }

    /// Whether the app is in one of the folders for apps. Elsewhere, as in a disk image or among the downloads, macOS may
    /// run it from a temporary place, which breaks starting at login, permissions and updates.
    public static func isInstalled(_ app: URL, home: URL) -> Bool {
        let path = app.standardizedFileURL.path.lowercased()
        return [URL(fileURLWithPath: "/"), home].contains {
            path.hasPrefix($0.appendingPathComponent("Applications").standardizedFileURL.path.lowercased() + "/")
        }
    }
}
