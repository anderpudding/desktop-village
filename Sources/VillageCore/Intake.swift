import Foundation

public struct DuplicateFilter {
    private static let pruneInterval: TimeInterval = 3600

    private let window: TimeInterval
    private var seen: [Int: Date] = [:]
    private var lastPrune: Date?
    var count: Int { seen.count }

    public init(window: TimeInterval = 86_400) {
        self.window = window
    }

    /// Returns false when the same identity was admitted within `window`.
    public mutating func admit(_ item: DeletedItem, at: Date) -> Bool {
        pruneIfDue(at)
        if let last = seen[item.identity], at.timeIntervalSince(last) < window {
            return false
        }
        seen[item.identity] = at
        return true
    }

    /// Going through every entry for every file would make a bulk delete O(N²).
    private mutating func pruneIfDue(_ now: Date) {
        if let last = lastPrune, (0..<Self.pruneInterval).contains(now.timeIntervalSince(last)) { return }
        lastPrune = now
        seen = seen.filter { now.timeIntervalSince($0.value) < window }
    }
}

public struct DeletionBatch: Equatable, Sendable {
    public var items: [DeletedItem]
    public var startedAt: Date

    public init(items: [DeletedItem], startedAt: Date) {
        self.items = items
        self.startedAt = startedAt
    }
}

public struct DeletionBatcher {
    private let quietWindow: TimeInterval
    private var items: [DeletedItem] = []
    private var startedAt: Date?
    private var lastAddedAt: Date?

    public init(quietWindow: TimeInterval = 2) {
        self.quietWindow = quietWindow
    }

    public mutating func add(_ newItems: [DeletedItem], at: Date) {
        guard !newItems.isEmpty else { return }
        if startedAt == nil { startedAt = at }
        items.append(contentsOf: newItems)
        lastAddedAt = at
    }

    public mutating func flush(now: Date) -> DeletionBatch? {
        guard let start = startedAt, let last = lastAddedAt,
              now.timeIntervalSince(last) >= quietWindow else { return nil }
        let batch = DeletionBatch(items: items, startedAt: start)
        items = []
        startedAt = nil
        lastAddedAt = nil
        return batch
    }
}

/// Takes in what is thrown away. Each new file goes to the scene once, right away, and into the batch to
/// be scored once, so what is shown and what is scored never differ.
public struct DeletionIntake {
    private var duplicates = DuplicateFilter()
    private var batcher = DeletionBatcher()

    public init() {}

    /// Returns what to show now.
    public mutating func take(_ items: [DeletedItem], at: Date, paused: Bool) -> [Category] {
        guard !paused else { return [] }
        let new = items.filter { duplicates.admit($0, at: at) }
        batcher.add(new, at: at)
        return new.map(\.category)
    }

    /// What to score now, if anything.
    public mutating func flush(now: Date) -> DeletionBatch? {
        batcher.flush(now: now)
    }
}
