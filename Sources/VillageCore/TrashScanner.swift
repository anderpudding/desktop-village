import Foundation

public enum TrashScanner {
    public static func entries(in dir: URL) throws -> Set<String> {
        let names = try CloudFiles.withoutDownloading { try FileManager.default.contentsOfDirectory(atPath: dir.path) }
        return Set(names.filter { $0 != ".DS_Store" && !$0.hasPrefix(".") })
    }

    public static func newEntries(previous: Set<String>, current: Set<String>) -> [String] {
        current.subtracting(previous).sorted()
    }

    private static let keys: [URLResourceKey] = [
        .fileSizeKey, .creationDateKey, .contentModificationDateKey,
        .isDirectoryKey, .isPackageKey, .isRegularFileKey,
    ]

    /// A folder yields the files inside it, or itself when it cannot be listed, as when it is only in the
    /// cloud. Something that has already vanished yields nothing.
    public static func readItems(at url: URL, maxFiles: Int = 500) -> [DeletedItem] {
        CloudFiles.withoutDownloading { read(url, maxFiles) }
    }

    private static func read(_ url: URL, _ maxFiles: Int) -> [DeletedItem] {
        guard maxFiles > 0, let values = try? url.resourceValues(forKeys: Set(keys)) else { return [] }
        let isDir = values.isDirectory ?? false
        let isPackage = values.isPackage ?? false
        if !isDir || isPackage {
            return [makeItem(url: url, values: values)]
        }
        switch listingError(url) {
        case 0: break
        case ENOENT: return []
        default: return [makeItem(url: url, values: values)]
        }
        guard let en = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }
        var items: [DeletedItem] = []
        for case let child as URL in en {
            let v = try? child.resourceValues(forKeys: Set(keys))
            if v?.isPackage == true || v?.isRegularFile == true {
                items.append(makeItem(url: child, values: v))
                if items.count >= maxFiles { break }
            }
        }
        return items
    }

    /// Why a folder cannot be listed, as an errno; 0 when it can.
    private static func listingError(_ url: URL) -> Int32 {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return errno }
        guard info.st_flags & UInt32(SF_DATALESS) == 0 else { return EDEADLK }   // only in the cloud
        guard let dir = opendir(url.path) else { return errno }
        defer { closedir(dir) }
        errno = 0
        return readdir(dir) == nil ? errno : 0
    }

    /// Sum of regular-file sizes inside a package; stops after visiting 20,000 entries.
    private static func packageSize(_ url: URL) -> Int64 {
        let k: [URLResourceKey] = [.fileSizeKey, .totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: k) else { return 0 }
        var total: Int64 = 0
        var visited = 0
        for case let child as URL in en {
            visited += 1
            if visited > 20_000 { break }
            guard let v = try? child.resourceValues(forKeys: Set(k)), v.isRegularFile == true else { continue }
            total += Int64(v.fileSize ?? v.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    private static func makeItem(url: URL, values: URLResourceValues?) -> DeletedItem {
        let ext = url.pathExtension.lowercased()
        let isPackage = values?.isPackage ?? false
        let size = isPackage ? packageSize(url) : Int64(values?.fileSize ?? 0)
        let name = url.lastPathComponent
        var hasher = Hasher()
        hasher.combine(name)
        hasher.combine(size)
        return DeletedItem(
            category: FileClassifier.category(forExtension: ext),
            ext: ext,
            sizeBytes: size,
            isDirectory: values?.isDirectory ?? false,
            createdAt: values?.creationDate,
            modifiedAt: values?.contentModificationDate,
            nameFlags: NameAnalyzer.flags(for: name),
            identity: hasher.finalize())
    }
}
