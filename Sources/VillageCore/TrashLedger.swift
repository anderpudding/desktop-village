import Foundation

/// Remembers what was in each trash folder, in memory only, to tell what has been thrown away since.
public struct TrashLedger: Sendable {
    public enum Look: Equatable, Sendable {
        case added([URL])
        case unreadable
    }

    private var known: [String: Set<String>] = [:]   // by folder path
    private var seen: Set<String> = []   // folders that have existed

    public init() {}

    /// What has appeared in `folder` since the last look. The first look only takes note of what is there,
    /// and so does the first look after the folder was gone or closed to us: nothing that arrived unseen is
    /// ever counted.
    public mutating func look(at folder: URL) -> Look {
        let path = folder.path
        guard let current = try? TrashScanner.entries(in: folder) else {
            switch Self.statError(path) {
            case ENOENT where !seen.contains(path):
                known[path] = []   // a volume has no trash folder until something on it is thrown away
                return .added([])
            case 0:
                seen.insert(path)
                known[path] = nil
            case ENOENT:
                known[path] = nil
            default:
                break   // a hiccup says nothing about the folder: what we knew still holds
            }
            return .unreadable
        }
        seen.insert(path)
        let previous = known.updateValue(current, forKey: path)
        guard let previous else { return .added([]) }
        return .added(TrashScanner.newEntries(previous: previous, current: current)
            .map { folder.appendingPathComponent($0) })
    }

    private static func statError(_ path: String) -> Int32 {
        CloudFiles.withoutDownloading {
            var info = stat()
            return stat(path, &info) == 0 ? 0 : errno
        }
    }

    /// The first look after this only takes note again.
    public mutating func forget(where isGone: (_ path: String) -> Bool) {
        known = known.filter { !isGone($0.key) }
        seen = seen.filter { !isGone($0) }
    }
}
