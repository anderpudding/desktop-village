import Foundation

/// Remembers what was in each trash folder, in memory only, to tell what has been thrown away since.
public struct TrashLedger: Sendable {
    public enum Look: Equatable, Sendable {
        case added([URL])
        case unreadable
    }

    private var known: [String: Set<String>] = [:]   // by folder path

    public init() {}

    /// What has appeared in `folder` since the last look. The first look only takes note of what is there,
    /// and so does the first look after a failed one: nothing that arrived unseen is ever counted.
    public mutating func look(at folder: URL) -> Look {
        let previous = known[folder.path]
        guard let current = try? TrashScanner.entries(in: folder) else {
            known[folder.path] = nil
            // A volume has no trash folder until something on it is thrown away.
            if previous == nil, !FileManager.default.fileExists(atPath: folder.path) {
                known[folder.path] = []
                return .added([])
            }
            return .unreadable
        }
        known[folder.path] = current
        guard let previous else { return .added([]) }
        return .added(TrashScanner.newEntries(previous: previous, current: current)
            .map { folder.appendingPathComponent($0) })
    }

    public mutating func forget(_ folder: URL) {
        known[folder.path] = nil
    }
}
