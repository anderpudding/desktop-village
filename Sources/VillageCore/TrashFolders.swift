import Foundation

/// Which folders to watch. Only `primary` decides whether we have access to the trash at all.
public struct TrashFolders: Equatable, Sendable {
    public var primary: URL
    /// Watched only while they exist; what is in them when they appear never counts.
    public var extras: [URL]

    public init(primary: URL, extras: [URL]) {
        self.primary = primary
        self.extras = extras
    }

    #if !DV_RELEASE
    /// Development aid: folders separated by ":", the first being the primary. nil when there are none.
    public init?(standIn: String?) {
        let folders = (standIn ?? "").split(separator: ":").map { Self.folder(String($0)) }
        guard let first = folders.first else { return nil }
        self.init(primary: first, extras: Array(folders.dropFirst()))
    }
    #endif

    /// The primary first. `volumes` are watched whether or not they exist yet.
    public func watched(volumes: [URL], exists: (URL) -> Bool) -> [URL] {
        var seen: Set<String> = []
        return ([primary] + extras.filter(exists) + volumes).filter { seen.insert($0.path).inserted }
    }

    public static func folder(_ path: String) -> URL {
        URL(fileURLWithPath: path, isDirectory: true)
    }
}
