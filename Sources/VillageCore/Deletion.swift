import Foundation

public struct NameFlags: Codable, Equatable, Sendable {
    public var finalCount: Int
    public var isScreenshot: Bool
    public var isUntitled: Bool
    public var hasCopyMarker: Bool

    public init(finalCount: Int, isScreenshot: Bool, isUntitled: Bool, hasCopyMarker: Bool) {
        self.finalCount = finalCount
        self.isScreenshot = isScreenshot
        self.isUntitled = isUntitled
        self.hasCopyMarker = hasCopyMarker
    }
}

public enum NameAnalyzer {
    public static func flags(for fileName: String) -> NameFlags {
        let name = fileName.precomposedStringWithCanonicalMapping
        let lower = name.lowercased()
        let stem = (name as NSString).deletingPathExtension

        let finalCount = occurrences(of: "최종", in: name) + occurrences(of: "final", in: lower)
        let isScreenshot = name.contains("스크린샷") || lower.contains("screenshot") || lower.contains("screen shot")
        let isUntitled = lower.contains("untitled") || name.contains("제목 없음") || name.contains("무제")
        let hasCopyMarker = lower.contains("copy") || name.contains("복사본") || endsWithCopyNumber(stem)
        return NameFlags(finalCount: finalCount, isScreenshot: isScreenshot,
                         isUntitled: isUntitled, hasCopyMarker: hasCopyMarker)
    }

    private static func occurrences(of needle: String, in haystack: String) -> Int {
        haystack.components(separatedBy: needle).count - 1
    }

    /// True when the stem ends with a space followed by a number in 2...99.
    private static func endsWithCopyNumber(_ stem: String) -> Bool {
        guard let spaceIdx = stem.lastIndex(of: " ") else { return false }
        let tail = stem[stem.index(after: spaceIdx)...]
        guard (1...2).contains(tail.count), tail.allSatisfy({ $0.isASCII && $0.isNumber }),
              let n = Int(tail) else { return false }
        return (2...99).contains(n)
    }
}

public struct DeletedItem: Equatable, Sendable {
    public var category: Category
    public var ext: String
    public var sizeBytes: Int64
    public var isDirectory: Bool
    public var createdAt: Date?
    public var modifiedAt: Date?
    /// When intake received this deletion, in memory only. Nil until it joins a batch;
    /// manually constructed batches fall back to their start time.
    public var receivedAt: Date?
    public var nameFlags: NameFlags
    /// In-memory only hash of (original name, size); the name itself is never stored.
    public var identity: Int

    public init(category: Category, ext: String, sizeBytes: Int64, isDirectory: Bool,
                createdAt: Date?, modifiedAt: Date?, nameFlags: NameFlags, identity: Int,
                receivedAt: Date? = nil) {
        self.category = category
        self.ext = ext
        self.sizeBytes = sizeBytes
        self.isDirectory = isDirectory
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.receivedAt = receivedAt
        self.nameFlags = nameFlags
        self.identity = identity
    }
}
