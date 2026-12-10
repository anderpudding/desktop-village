import AppKit
import VillageCore

/// Where the trash is and whether we may look at it.
///
/// `DV_TRASH_DIR=<folder>[:<folder>...]` (development only) stands in for the trash, the first for ~/.Trash.
enum TrashAccess {
    #if DV_RELEASE
    private static let standIn: TrashFolders? = nil
    #else
    private static let standIn = TrashFolders(standIn: ProcessInfo.processInfo.environment["DV_TRASH_DIR"])
    #endif

    private static let folders: TrashFolders = standIn ?? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return TrashFolders(
            primary: home.appendingPathComponent(".Trash", isDirectory: true),
            extras: [home.appendingPathComponent("Library/Mobile Documents/.Trash", isDirectory: true)])   // iCloud
    }()

    /// The trash that decides whether we have access.
    static var homeTrash: URL { folders.primary }

    /// `homeTrash` first, then the iCloud trash and the trash of every mounted local volume.
    /// Only touch the others with Full Disk Access: without it macOS asks the user about them.
    static var trashURLs: [URL] {
        folders.watched(volumes: standIn == nil ? localVolumes() : []) { url in
            CloudFiles.withoutDownloading { FileManager.default.fileExists(atPath: url.path) }
        }
    }

    /// Only an attempt to list the trash; macOS never asks the user about this one.
    static func hasFullDiskAccess() -> Bool {
        CloudFiles.withoutDownloading {
            guard let dir = opendir(homeTrash.path) else { return false }
            defer { closedir(dir) }
            return readdir(dir) != nil   // "." at least
        }
    }

    static func openPrivacySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    /// The trash of local, writable volumes, whether or not it exists yet. Asks the kernel's mount table, so a
    /// disk that does not answer cannot hold this up.
    private static func localVolumes() -> [URL] {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return [] }
        var table = Array<statfs>(repeating: .init(), count: Int(count))
        let filled = getfsstat(&table, count * Int32(MemoryLayout<Darwin.statfs>.stride), MNT_NOWAIT)
        return table.prefix(max(0, Int(filled))).compactMap { volume in
            let flags = Int32(bitPattern: volume.f_flags)
            guard flags & MNT_LOCAL != 0, flags & (MNT_RDONLY | MNT_DONTBROWSE) == 0 else { return nil }
            let path = withUnsafeBytes(of: volume.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return path.hasPrefix("/Volumes/") ? TrashFolders.folder("\(path)/.Trashes/\(getuid())") : nil
        }
    }
}
