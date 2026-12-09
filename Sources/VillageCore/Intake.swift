import Foundation

public struct DuplicateFilter {
    private let window: TimeInterval
    private var seen: [Int: Date] = [:]

    public init(window: TimeInterval = 86_400) {
        self.window = window
    }

    /// Returns false when the same identity was admitted within `window`.
    public mutating func admit(_ item: DeletedItem, at: Date) -> Bool {
        seen = seen.filter { at.timeIntervalSince($0.value) < window }
        if let last = seen[item.identity], at.timeIntervalSince(last) < window {
            return false
        }
        seen[item.identity] = at
        return true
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
