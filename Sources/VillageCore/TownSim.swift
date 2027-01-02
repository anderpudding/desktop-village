import Foundation

public enum SimEvent: Equatable, Sendable {
    case delivered(category: Category, count: Int, x: Double)
}

public enum VillagerPastime: Int, CaseIterable, Sendable {
    case pause, lookAround, read, tend
}

public struct VillagerEncounter: Equatable, Sendable {
    public let partnerID: Int
    public let elapsed: Double
    public let duration: Double
    public let isInitiator: Bool
    /// The initiator has a relic and lets the other one see it.
    public var showsRelic = false
    /// The moment for an exclamation mark over the one who sees it.
    public var isSurprised: Bool { showsRelic && !isInitiator && (0.2..<1.2).contains(elapsed) }
}

public struct TownEntrance: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case home, research }
    public let id: Int
    public let x: Double
    public let kind: Kind
    public init(id: Int, x: Double, kind: Kind) { self.id=id;self.x=x;self.kind=kind }
}

public enum VisitPhase: String, CaseIterable, Sendable { case approaching, entering, inside, exiting, leaving }

public struct VillagerVisit: Equatable, Sendable {
    public let entranceID: Int
    public let phase: VisitPhase
    public let elapsed: Double
    public var isVisible: Bool { phase != .inside && !(phase == .exiting && elapsed<0.15) }
    public var opensDoor: Bool { phase == .entering || phase == .exiting || phase == .leaving }
}

public struct VillagerState: Equatable, Sendable {
    public let id: Int
    public let x: Double
    /// -1 (left) or 1 (right).
    public let facing: Int
    public let carrying: Category?
    public let isWalking: Bool
    public let carryingBundle: Bool
    public let pastime: VillagerPastime
    /// Start and end of a rest are neutral; the middle holds the activity.
    public let pastimeProgress: Double
    public let encounter: VillagerEncounter?
    public let visit: VillagerVisit?
    /// The relic this resident has with them, while it can be seen.
    public var relic: String? = nil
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
    static let firstOutingWait = 60.0
    static let outingWaits = 180.0...300.0
    static let outingLimit = 45.0
    /// A carrier strolls this long before looking for someone.
    static let outingStroll = 8.0
    static let showingTime = 3.0
    static let talkingGap = 9.0...12.0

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
        var pastime = VillagerPastime.pause
        var restDuration = 1.0
        var socialCooldown = 0.0
        var visitCooldown = 0.0
        var visit: Visit?
    }

    private struct Visit: Sendable {
        var entrance: TownEntrance
        var phase = VisitPhase.approaching
        var elapsed = 0.0
        var indoors: Double
        var exitFacing: Int
    }

    private struct Encounter: Sendable {
        var first: Int, second: Int
        var elapsed = 0.0
        var duration: Double
        var showsRelic = false
        func contains(_ id: Int) -> Bool { id == first || id == second }
    }

    /// One resident out with one relic, from leaving a door until entering one.
    private struct Outing: Sendable {
        var resident: Int
        var relic: String
        var isFresh: Bool
        var elapsed = 0.0
        var shown = false
        var isOver: Bool { shown || elapsed >= TownSim.outingLimit }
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
    private var encounter: Encounter?
    private var encounterWait = 0.0
    private var entrances: [TownEntrance] = []
    private var visitWait = 8.0
    private var routine = ResidentRoutine(sky:.day)
    private var routineVisitIndex = 0
    private var relics = RelicRotation()
    private var outing: Outing?
    private var outingWait = TownSim.firstOutingWait

    public var routinePhase: SkyPhase { routine.sky }

    /// Only future visits adopt the new habits: do not wake or teleport current visitors.
    public mutating func configureRoutine(sky: SkyPhase) {
        guard sky != routine.sky else { return }
        routine = ResidentRoutine(sky:sky)
        routineVisitIndex = 0
    }

    /// The renderer supplies only exposed, authored doorways in this simulation's range.
    public mutating func configureEntrances(_ new: [TownEntrance]) {
        var seen = Set<Int>()
        let valid = new.filter { $0.x.isFinite && (minX...maxX).contains($0.x) && seen.insert($0.id).inserted }
        guard valid != entrances else { return }
        clearVisits()
        entrances = valid
    }

    /// The relics of the village on show, in the order in which they were found.
    public mutating func configureRelics(_ ids: [String], village: UUID) {
        if relics.follow(ids, village: village) { endOuting() }
    }

    private mutating func startOuting(_ i: Int) {
        guard outing == nil, relics.hasFresh || outingWait <= 0 else { return }
        let isFresh = relics.hasFresh
        guard let relic = relics.next(using: &rng) else { return }
        outing = Outing(resident: people[i].id, relic: relic, isFresh: isFresh)
    }

    private mutating func endOuting() {
        guard let over = outing else { return }
        // Clear this first: cancelling a showing must not count as having seen the relic.
        outing = nil
        if let pair = encounter, pair.showsRelic, pair.contains(over.resident) { endEncounter() }
        outingWait = Double.random(in: Self.outingWaits, using: &rng)
        if over.isFresh && !over.isOver { relics.putBack(over.relic) }
    }

    /// Any free door will do, however far: a relic must not stay outside.
    private mutating func goHomeIfOver() {
        guard let outing, outing.isOver, encounter?.contains(outing.resident) != true,
              let i = people.firstIndex(where: { $0.id == outing.resident }), people[i].visit == nil else { return }
        let reserved = Set(people.compactMap { $0.visit?.entrance.id })
        let x = people[i].x
        guard let door = entrances.filter({ !reserved.contains($0.id) }).min(by: { abs($0.x - x) < abs($1.x - x) })
        else { return }
        sendInside(i, by: door)
    }

    private mutating func sendInside(_ i: Int, by door: TownEntrance) {
        let facing = door.x>=people[i].x ? 1 : -1
        people[i].visit = Visit(entrance:door,indoors:Double.random(in:routine.indoorTime(for:door.kind),using:&rng),exitFacing:-facing)
        people[i].target = nil;people[i].walking = false
        people[i].visitCooldown = Double.random(in:routine.residentCooldown,using:&rng)
    }

    private mutating func clearVisits() {
        endOuting()
        for i in people.indices where people[i].visit != nil {
            people[i].visit = nil;people[i].target = nil;people[i].walking = false
            people[i].wait = 1
        }
    }

    public init(villagerCount: Int, minX: Double, maxX: Double, seed: UInt64) {
        self.minX = minX.isFinite ? minX : 0
        self.maxX = maxX.isFinite ? max(maxX, self.minX) : self.minX
        rng = SeededRNG(seed: seed)
        grow(to: villagerCount)
    }

    public var villagers: [VillagerState] {
        people.map { v in
            var carried: File?
            if case .carrying(let fid) = v.mode { carried = items.first { $0.id == fid } }
            let resting: Bool
            if case .idle = v.mode { resting = v.target == nil } else { resting = false }
            let meeting = encounter.flatMap { pair -> VillagerEncounter? in
                guard pair.contains(v.id) else { return nil }
                return VillagerEncounter(partnerID:v.id == pair.first ? pair.second : pair.first,
                                         elapsed:pair.elapsed,duration:pair.duration,isInitiator:v.id == pair.first,
                                         showsRelic:pair.showsRelic)
            }
            return VillagerState(id: v.id, x: v.x, facing: v.facing, carrying: carried?.category,
                                 isWalking: v.walking, carryingBundle: carried?.isBundle ?? false,
                                 pastime: resting ? v.pastime : .pause,
                                 pastimeProgress: resting ? min(1,max(0,1-v.wait/v.restDuration)) : 0,
                                 encounter:meeting,visit:v.visit.map { .init(entranceID:$0.entrance.id,phase:$0.phase,elapsed:$0.elapsed) },
                                 relic:outing?.resident == v.id ? outing?.relic : nil)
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
        if (minX.isFinite && minX != self.minX) || (maxX.isFinite && maxX != self.maxX)
            || max(0,villagerCount) != people.count {
            // In this order: a showing that is cut short here does not count as seen.
            clearVisits();endEncounter()
        }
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
        entrances = entrances.filter { (self.minX...self.maxX).contains($0.x) }
    }

    private mutating func grow(to count: Int) {
        while people.count < max(0, count) {
            let x = Double.random(in: minX...maxX, using: &rng)
            let wait = Double.random(in: 0.5...3, using: &rng)
            people.append(Villager(id: nextVillagerID, x: x, wait: wait,
                                  pastime: VillagerPastime.allCases[nextVillagerID % 4], restDuration: wait))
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
        encounterWait = max(0,encounterWait-dt)
        visitWait = max(0,visitWait-dt)
        if outing != nil { outing?.elapsed += dt } else { outingWait = max(0,outingWait-dt) }
        for i in people.indices {
            people[i].socialCooldown = max(0,people[i].socialCooldown-dt)
            people[i].visitCooldown = max(0,people[i].visitCooldown-dt)
        }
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
                guard case .idle = v.mode, v.visit == nil || v.visit?.phase == .approaching,
                      v.id != outing?.resident else { continue }
                if best == nil || abs(v.x - items[fi].x) < abs(people[best!].x - items[fi].x) { best = pi }
            }
            guard let pi = best else { break }
            people[pi].mode = .fetching(items[fi].id)
            people[pi].target = nil
            people[pi].visit = nil
            items[fi].phase = .claimed
        }

        updateEncounters(dt)
        goHomeIfOver()
        startVisitIfReady()

        // Villagers.
        var delivered: [Int] = []
        for pi in people.indices {
            switch people[pi].mode {
            case .idle:
                if people[pi].visit != nil { visit(pi,dt) }
                else if encounter?.contains(people[pi].id) != true { wander(pi, dt) }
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
                    rest(pi)
                }
                items[fi].x = people[pi].x
            }
        }
        if !delivered.isEmpty { items.removeAll { delivered.contains($0.id) } }
    }

    private mutating func endEncounter() {
        guard let pair = encounter else { return }
        if pair.showsRelic { outing?.shown = true }
        encounter = nil
        encounterWait = 1.8
    }

    private mutating func updateEncounters(_ dt: Double) {
        if var pair = encounter {
            let members = people.filter { pair.contains($0.id) }
            let available = members.count == 2 && members.allSatisfy {
                if case .idle = $0.mode { return true }; return false
            }
            // Claims have already happened: work breaks the entire pair in this substep.
            if !available || pair.elapsed+dt >= pair.duration { endEncounter() }
            else { pair.elapsed += dt; encounter = pair }
        }
        guard encounter == nil, encounterWait <= 0 else { return }
        if showRelicIfMet() { return }
        var best: (Int,Int,Double)?
        for a in people.indices {
            guard case .idle = people[a].mode, people[a].id != outing?.resident, people[a].visit == nil, people[a].walking, people[a].socialCooldown <= 0,
                  let targetA = people[a].target else { continue }
            for b in people.indices where b>a {
                guard case .idle = people[b].mode, people[b].id != outing?.resident, people[b].visit == nil, people[b].walking, people[b].socialCooldown <= 0,
                      let targetB = people[b].target else { continue }
                let gap = abs(people[a].x-people[b].x)
                guard Self.talkingGap.contains(gap) else { continue }
                let approaching = people[a].x < people[b].x
                    ? targetA > people[a].x && targetB < people[b].x
                    : targetA < people[a].x && targetB > people[b].x
                guard approaching else { continue }
                if best == nil || gap < best!.2 { best = (a,b,gap) }
            }
        }
        guard let (a,b,_) = best else { return }
        encounter = Encounter(first:people[a].id,second:people[b].id,
                              duration:Double.random(in:2.8...3.6,using:&rng))
        for i in [a,b] { people[i].walking = false;people[i].socialCooldown = Double.random(in:22...34,using:&rng) }
        people[a].facing = people[a].x < people[b].x ? 1 : -1
        people[b].facing = -people[a].facing
    }

    private func canSeeRelic(_ v: Villager) -> Bool {
        guard case .idle = v.mode else { return false }
        return v.visit == nil && v.id != outing?.resident
    }

    /// Unlike a greeting, this may also stop someone who is resting or has just talked.
    private mutating func showRelicIfMet() -> Bool {
        guard let outing, !outing.isOver, outing.elapsed >= Self.outingStroll,
              let a = people.firstIndex(where: { $0.id == outing.resident }), people[a].visit == nil else { return false }
        func gap(_ i: Int) -> Double { abs(people[i].x - people[a].x) }
        guard let b = people.indices.filter({ canSeeRelic(people[$0]) && Self.talkingGap.contains(gap($0)) })
            .min(by: { gap($0) < gap($1) }) else { return false }
        encounter = Encounter(first: people[a].id, second: people[b].id, duration: Self.showingTime, showsRelic: true)
        for i in [a, b] {
            people[i].walking = false
            people[i].socialCooldown = Double.random(in: 22...34, using: &rng)
        }
        people[a].facing = people[a].x < people[b].x ? 1 : -1
        people[b].facing = -people[a].facing
        return true
    }

    /// Just in front of the nearest resident who has time; nil when there is none.
    private func placeToShowRelic(from x: Double) -> Double? {
        guard let other = people.filter(canSeeRelic).min(by: { abs($0.x - x) < abs($1.x - x) }) else { return nil }
        return [other.x - 10, other.x + 10].filter { (minX...maxX).contains($0) }.min { abs($0 - x) < abs($1 - x) }
    }

    private mutating func startVisitIfReady() {
        // A relic on its way home has the next free door.
        guard visitWait<=0, !entrances.isEmpty, outing?.isOver != true,
              people.filter({ $0.visit != nil }).count < routine.visitorLimit(population:people.count) else { return }
        let reserved = Set(people.compactMap { $0.visit?.entrance.id })
        var choices: [(Int,TownEntrance)] = []
        for i in people.indices {
            guard case .idle = people[i].mode, people[i].id != outing?.resident, people[i].visit == nil, people[i].visitCooldown<=0,
                  encounter?.contains(people[i].id) != true else { continue }
            for door in entrances where !reserved.contains(door.id) && abs(door.x-people[i].x)<=36 {
                choices.append((i,door))
            }
        }
        guard !choices.isEmpty else { return }
        let destination = routine.destination(at:routineVisitIndex)
        let preferred = choices.filter { $0.1.kind == destination }
        let options = preferred.isEmpty ? choices : preferred
        let (i,door) = options[Int.random(in:0..<options.count,using:&rng)]
        routineVisitIndex = (routineVisitIndex+1) % 60 // common period of the four destination cycles
        sendInside(i,by:door)
        visitWait = Double.random(in:routine.startInterval,using:&rng)
    }

    private mutating func visit(_ i: Int, _ dt: Double) {
        guard var trip = people[i].visit else { return }
        switch trip.phase {
        case .approaching:
            if move(i,to:trip.entrance.x,speed:Self.wanderSpeed,dt) {
                trip.phase = .entering;trip.elapsed = 0
                if outing?.resident == people[i].id { endOuting() }
            }
        case .entering,.inside,.exiting:
            people[i].walking = false;trip.elapsed += dt
            let duration = trip.phase == .inside ? trip.indoors : 1.4
            if trip.elapsed>=duration {
                trip.elapsed = 0
                switch trip.phase {
                case .entering: trip.phase = .inside
                case .inside: trip.phase = .exiting;people[i].facing = trip.exitFacing
                default: trip.phase = .leaving;startOuting(i)
                }
            }
        case .leaving:
            let destination = clamp(trip.entrance.x+Double(trip.exitFacing)*9)
            if move(i,to:destination,speed:Self.wanderSpeed,dt) {
                people[i].visit = nil;rest(i);return
            }
        }
        people[i].visit = trip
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
        let isCarrier = outing?.resident == people[pi].id
        if let t = people[pi].target {
            if move(pi, to: t, speed: TownSim.wanderSpeed, dt) {
                people[pi].target = nil
                rest(pi)
                if isCarrier { people[pi].wait = min(people[pi].wait, 1) }
            }
            return
        }
        people[pi].walking = false
        people[pi].wait -= dt
        if people[pi].wait <= 0 {
            let x = people[pi].x
            if isCarrier, let outing, outing.elapsed >= Self.outingStroll, let place = placeToShowRelic(from: x) {
                people[pi].target = place
                return
            }
            people[pi].target = clamp(x + Double.random(in: -40...40, using: &rng))
        }
    }

    private mutating func rest(_ pi: Int) {
        // Habits differ, but no activity blocks a claim in the next substep.
        let choices: [VillagerPastime] = [.pause,.lookAround,.read,.tend,.pause,.lookAround]
        let offset = Int.random(in: 0..<choices.count, using: &rng)
        let activity = choices[(offset + people[pi].id) % choices.count]
        let duration = Double.random(in: activity == .read ? 4...7 : 2.5...5, using: &rng)
        people[pi].pastime = activity
        people[pi].wait = duration
        people[pi].restDuration = duration
    }
}
