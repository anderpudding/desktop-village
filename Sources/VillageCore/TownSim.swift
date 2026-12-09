import Foundation

public enum SimEvent: Equatable, Sendable {
    case delivered(category: Category, count: Int, x: Double)
}

public struct VillagerState: Equatable, Sendable {
    public let id: Int
    public let x: Double
    /// -1 (left) or 1 (right).
    public let facing: Int
    public let carrying: Category?
    public let isWalking: Bool
}

public struct FileState: Equatable, Sendable {
    public let id: Int
    public let category: Category
    public let x: Double
    public let height: Double
    public let isBundle: Bool
    public let isCarried: Bool
    /// Which way the villager carrying it faces (-1 or 1); nil when not carried.
    public let carrierFacing: Int?
}

public struct ReplayQueue: Sendable {
    private var entries: [(at: Date, categories: [Category])] = []
    private let maxAge: TimeInterval
    private let capacity: Int

    public init(maxAge: TimeInterval = 600, capacity: Int = 50) {
        self.maxAge = maxAge
        self.capacity = max(0, capacity)
    }

    /// Capacity counts files across all pushes; the oldest files are dropped first.
    public mutating func push(_ categories: [Category], at: Date) {
        guard !categories.isEmpty else { return }
        entries.append((at, categories))
        var excess = entries.reduce(0) { $0 + $1.categories.count } - capacity
        while excess > 0, !entries.isEmpty {
            let n = entries[0].categories.count
            if n <= excess {
                excess -= n
                entries.removeFirst()
            } else {
                entries[0].categories.removeFirst(excess)
                excess = 0
            }
        }
    }

    /// Returns what is still fresh (an entry exactly `maxAge` old counts as fresh), oldest first, and empties the queue.
    public mutating func drain(now: Date) -> [[Category]] {
        let fresh = entries.enumerated()
            .filter { now.timeIntervalSince($0.element.at) <= maxAge && !$0.element.categories.isEmpty }
            .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
            .map(\.element.categories)
        entries = []
        return fresh
    }
}

public struct TownSim: Sendable {
    public static let wanderSpeed = 6.0
    public static let fetchSpeed = 20.0
    public static let carrySpeed = 16.0
    public static let gravity = 120.0
    public static let fileCap = 20
    static let bundleDropHeight = 100.0
    static let maxSubstep = 0.1

    private enum Mode: Sendable { case idle, fetching(Int), carrying(Int) }
    private enum Phase: Sendable { case falling, ground, claimed, carried }

    private struct Villager: Sendable {
        var id: Int
        var x: Double
        var facing = 1
        var mode = Mode.idle
        var wait: Double
        var target: Double?
        var walking = false
    }

    private struct File: Sendable {
        var id: Int
        var category: Category
        var count: Int
        var isBundle: Bool
        var x: Double
        var height: Double
        var fromX: Double
        var startHeight: Double
        var landingX: Double
        var phase: Phase
    }

    private var minX: Double
    private var maxX: Double
    private var rng: SeededRNG
    private var people: [Villager] = []
    private var items: [File] = []
    private var nextVillagerID = 0
    private var nextFileID = 0

    public init(villagerCount: Int, minX: Double, maxX: Double, seed: UInt64) {
        self.minX = minX.isFinite ? minX : 0
        self.maxX = maxX.isFinite ? max(maxX, self.minX) : self.minX
        rng = SeededRNG(seed: seed)
        grow(to: villagerCount)
    }

    public var villagers: [VillagerState] {
        people.map { v in
            var carried: Category?
            if case .carrying(let fid) = v.mode { carried = items.first { $0.id == fid }?.category }
            return VillagerState(id: v.id, x: v.x, facing: v.facing, carrying: carried, isWalking: v.walking)
        }
    }

    public var files: [FileState] {
        items.map { item in
            var carrierFacing: Int?
            if item.phase == .carried {
                carrierFacing = people.first { if case .carrying(item.id) = $0.mode { return true }; return false }?.facing
            }
            return FileState(id: item.id, category: item.category, x: item.x, height: item.height,
                             isBundle: item.isBundle, isCarried: item.phase == .carried,
                             carrierFacing: carrierFacing)
        }
    }

    // MARK: Configuration

    /// Keeps existing villagers (and their work) where possible. Removed villagers, idle ones first, give
    /// back any file they were carrying or fetching: it returns to the ground unclaimed.
    public mutating func configure(villagerCount: Int, minX: Double, maxX: Double) {
        if minX.isFinite { self.minX = minX }
        if maxX.isFinite { self.maxX = maxX }
        self.maxX = max(self.maxX, self.minX)
        for i in people.indices {
            people[i].x = clamp(people[i].x)
            if let t = people[i].target { people[i].target = clamp(t) }
        }
        for i in items.indices {
            items[i].x = clamp(items[i].x)
            items[i].landingX = clamp(items[i].landingX)
            items[i].fromX = clamp(items[i].fromX)
        }
        let want = max(0, villagerCount)
        if people.count > want {
            let rank: (Villager) -> Int = {
                switch $0.mode { case .idle: 0; case .fetching: 1; case .carrying: 2 }
            }
            var removeCount = people.count - want
            while removeCount > 0 {
                // Idle first, then fetching, then carrying; the highest index within a rank.
                let idx = people.indices.min { (rank(people[$0]), -$0) < (rank(people[$1]), -$1) }!
                release(people[idx])
                people.remove(at: idx)
                removeCount -= 1
            }
        } else {
            grow(to: want)
        }
    }

    private mutating func grow(to count: Int) {
        while people.count < max(0, count) {
            let x = Double.random(in: minX...maxX, using: &rng)
            let wait = Double.random(in: 0.5...3, using: &rng)
            people.append(Villager(id: nextVillagerID, x: x, wait: wait))
            nextVillagerID += 1
        }
    }

    private mutating func release(_ v: Villager) {
        switch v.mode {
        case .idle: break
        case .fetching(let fid), .carrying(let fid):
            if let i = items.firstIndex(where: { $0.id == fid }) {
                items[i].phase = .ground
                items[i].height = 0
                if case .carrying = v.mode { items[i].x = clamp(v.x) }
            }
        }
    }

    private func clamp(_ x: Double) -> Double {
        x.isFinite ? min(max(x, minX), maxX) : minX
    }

    // MARK: Dropping

    /// False when 20 files are already on screen (carried ones and bundles count).
    public mutating func dropFile(category: Category, fromX: Double, fromHeight: Double, landingX: Double) -> Bool {
        guard items.count < TownSim.fileCap else { return false }
        add(category: category, count: 1, isBundle: false, fromX: fromX, height: fromHeight, landingX: landingX)
        return true
    }

    /// Always accepted (a count below 1 is ignored).
    /// Without a start it falls straight down from a little above the village.
    public mutating func dropBundle(category: Category, count: Int, fromX: Double? = nil, fromHeight: Double? = nil, landingX: Double) {
        guard count >= 1 else { return }
        add(category: category, count: count, isBundle: true, fromX: fromX ?? landingX,
            height: fromHeight ?? TownSim.bundleDropHeight, landingX: landingX)
    }

    /// False when no bundle of this category is falling or waiting on the ground.
    public mutating func addToWaitingBundle(category: Category, count: Int) -> Bool {
        guard let i = items.firstIndex(where: { $0.isBundle && $0.category == category && $0.phase != .carried }) else {
            return false
        }
        items[i].count += max(0, count)
        return true
    }

    private mutating func add(category: Category, count: Int, isBundle: Bool, fromX: Double, height: Double, landingX: Double) {
        let landing = clamp(landingX)
        let h = height.isFinite ? max(0, height) : 0
        items.append(File(id: nextFileID, category: category, count: count, isBundle: isBundle, x: h > 0 ? clamp(fromX) : landing,
                          height: h, fromX: clamp(fromX), startHeight: h, landingX: landing,
                          phase: h > 0 ? .falling : .ground))
        nextFileID += 1
    }

    // MARK: Stepping

    public mutating func step(dt: Double, buildingX: (Category) -> Double?) -> [SimEvent] {
        guard dt.isFinite, dt > 0 else { return [] }
        var events: [SimEvent] = []
        var left = dt
        while left > 0 {
            let chunk = min(left, TownSim.maxSubstep)
            left -= chunk
            substep(chunk, buildingX: buildingX, events: &events)
        }
        return events
    }

    private mutating func substep(_ dt: Double, buildingX: (Category) -> Double?, events: inout [SimEvent]) {
        // Falling.
        for i in items.indices where items[i].phase == .falling {
            items[i].height -= TownSim.gravity * dt
            if items[i].height <= 0 {
                items[i].height = 0
                items[i].x = items[i].landingX
                items[i].phase = .ground
            } else {
                let t = items[i].height / items[i].startHeight
                items[i].x = items[i].landingX + (items[i].fromX - items[i].landingX) * t
            }
        }

        // Claims: each ground file goes to the nearest idle villager (ties: lower index).
        for fi in items.indices where items[fi].phase == .ground {
            var best: Int?
            for (pi, v) in people.enumerated() {
                guard case .idle = v.mode else { continue }
                if best == nil || abs(v.x - items[fi].x) < abs(people[best!].x - items[fi].x) { best = pi }
            }
            guard let pi = best else { break }
            people[pi].mode = .fetching(items[fi].id)
            people[pi].target = nil
            items[fi].phase = .claimed
        }

        // Villagers.
        var delivered: [Int] = []
        for pi in people.indices {
            switch people[pi].mode {
            case .idle:
                wander(pi, dt)
            case .fetching(let fid):
                guard let fi = items.firstIndex(where: { $0.id == fid }) else { people[pi].mode = .idle; continue }
                if move(pi, to: items[fi].x, speed: TownSim.fetchSpeed, dt) {
                    items[fi].phase = .carried
                    people[pi].mode = .carrying(fid)
                }
            case .carrying(let fid):
                guard let fi = items.firstIndex(where: { $0.id == fid }) else { people[pi].mode = .idle; continue }
                let dest = buildingX(items[fi].category).map(clamp) ?? (minX + maxX) / 2
                if move(pi, to: dest, speed: TownSim.carrySpeed, dt) {
                    events.append(.delivered(category: items[fi].category, count: items[fi].count, x: dest))
                    delivered.append(fid)
                    people[pi].mode = .idle
                    people[pi].walking = false
                    people[pi].wait = Double.random(in: 1...4, using: &rng)
                }
                items[fi].x = people[pi].x
            }
        }
        if !delivered.isEmpty { items.removeAll { delivered.contains($0.id) } }
    }

    /// Moves toward `t`; true when arrived (with no movement left over).
    private mutating func move(_ pi: Int, to t: Double, speed: Double, _ dt: Double) -> Bool {
        let d = t - people[pi].x
        let stepLen = speed * dt
        if abs(d) <= stepLen {
            people[pi].x = t
            people[pi].walking = false
            return true
        }
        people[pi].x += d > 0 ? stepLen : -stepLen
        people[pi].facing = d > 0 ? 1 : -1
        people[pi].walking = true
        return false
    }

    private mutating func wander(_ pi: Int, _ dt: Double) {
        if let t = people[pi].target {
            if move(pi, to: t, speed: TownSim.wanderSpeed, dt) {
                people[pi].target = nil
                people[pi].wait = Double.random(in: 1...4, using: &rng)
            }
            return
        }
        people[pi].walking = false
        people[pi].wait -= dt
        if people[pi].wait <= 0 {
            let x = people[pi].x
            people[pi].target = clamp(x + Double.random(in: -40...40, using: &rng))
        }
    }
}
