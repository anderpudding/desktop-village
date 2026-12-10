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
    private let maxAge: TimeInterval
    private var items: [DeletedItem] = []
    private var startedAt: Date?
    private var lastAddedAt: Date?

    public init(quietWindow: TimeInterval = 2, maxAge: TimeInterval = 30) {
        self.quietWindow = quietWindow
        self.maxAge = maxAge
    }

    public mutating func add(_ newItems: [DeletedItem], at: Date) {
        guard !newItems.isEmpty else { return }
        if startedAt == nil { startedAt = at }
        items.append(contentsOf: newItems.map { item in
            var item = item
            item.receivedAt = at
            return item
        })
        lastAddedAt = at
    }

    /// The batch once things have been quiet for a while, or it has been open for `maxAge`. A clock that has
    /// been set back must not hold it up, so then it goes at once.
    public mutating func flush(now: Date) -> DeletionBatch? {
        guard let start = startedAt, let last = lastAddedAt,
              now.timeIntervalSince(last) >= quietWindow || now.timeIntervalSince(start) >= maxAge
                || now < last || now < start else { return nil }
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

/// Collects what a scan finds into reports: a full one, or whatever there is once the last report is a moment
/// ago. So the first file never waits for a slow one after it.
public struct ReportBuffer {
    private let capacity: Int
    private let interval: TimeInterval
    private var items: [DeletedItem] = []
    private var lastReport: TimeInterval?

    public init(capacity: Int = 200, interval: TimeInterval = 0.3) {
        self.capacity = capacity
        self.interval = interval
    }

    /// Returns what to report now, if anything. `now` is the system uptime, which never goes back.
    public mutating func add(_ new: [DeletedItem], at now: TimeInterval) -> [DeletedItem] {
        items += new
        if items.count < capacity, let last = lastReport, now - last < interval { return [] }
        return finish(at: now)
    }

    /// Returns all that is left.
    public mutating func finish(at now: TimeInterval) -> [DeletedItem] {
        guard !items.isEmpty else { return [] }
        lastReport = now
        defer { items = [] }
        return items
    }
}
