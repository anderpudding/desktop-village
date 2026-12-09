import AppKit

/// Where the trash is and whether we may look at it.
///
/// `DV_TRASH_DIR=<folder>` (development only) stands in for the trash.
enum TrashAccess {
    private static let standIn: URL? = ProcessInfo.processInfo.environment["DV_TRASH_DIR"]
        .flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }

    static var homeTrash: URL {
        standIn ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
    }

    /// `homeTrash` first, then the trash of every mounted local volume, whether or not it exists yet.
    /// Only touch the others with Full Disk Access: without it macOS asks about each volume.
    static var trashURLs: [URL] {
        guard standIn == nil else { return [homeTrash] }
        return [homeTrash] + localVolumes().map {
            URL(fileURLWithPath: "\($0)/.Trashes/\(getuid())", isDirectory: true)
        }
    }

    /// Only an attempt to list the trash; macOS never asks the user about this one.
    static func hasFullDiskAccess() -> Bool {
        guard let dir = opendir(homeTrash.path) else { return false }
        defer { closedir(dir) }
        return readdir(dir) != nil   // "." at least
    }

    static func openPrivacySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    /// Mount points of local, writable volumes. Asks the kernel's mount table, so a disk that does not
    /// answer cannot hold this up.
    private static func localVolumes() -> [String] {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return [] }
        var table = Array<statfs>(repeating: .init(), count: Int(count))
        let filled = getfsstat(&table, count * Int32(MemoryLayout<Darwin.statfs>.stride), MNT_NOWAIT)
        return table.prefix(max(0, Int(filled))).compactMap { volume in
            let flags = Int32(bitPattern: volume.f_flags)
            guard flags & MNT_LOCAL != 0, flags & (MNT_RDONLY | MNT_DONTBROWSE) == 0 else { return nil }
            let path = withUnsafeBytes(of: volume.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return path.hasPrefix("/Volumes/") ? path : nil
        }
    }
}
