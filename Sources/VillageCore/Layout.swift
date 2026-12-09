import Foundation

public enum PlacedKind: Hashable, Sendable {
    case landmark
    case building(Category, level: Int)
    case house(variant: Int, tall: Bool)
    case tree(variant: Int)
    case relic(id: String)
}

/// `x` is the left edge, in logical pixels.
public struct PlacedItem: Equatable, Sendable {
    public var kind: PlacedKind
    public var x: Int
    public var width: Int

    public init(kind: PlacedKind, x: Int, width: Int) {
        self.kind = kind
        self.x = x
        self.width = width
    }
}

public protocol ArtMetrics {
    func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int
}

public enum VillageLayout {
    static let plazaMargin = 6
    static let sceneMargin = 4

    /// Houses by level 1...8 (out-of-range levels clamp).
    public static func houseCount(level: Int) -> Int {
        [1, 2, 4, 6, 8, 10, 12, 14][clampLevel(level) - 1]
    }

    public static func villagerCount(level: Int) -> Int {
        2 + 2 * clampLevel(level)
    }

    private static func clampLevel(_ level: Int) -> Int { min(max(level, 1), 8) }

    private enum Role { case building, house, tree, relic }

    /// One thing on a side of the plaza. `order` ranks within its role: houses and trees are dropped
    /// highest-first (placed last = dropped first), relics lowest-first (oldest first).
    private struct Slot {
        var kind: PlacedKind
        var role: Role
        var order: Int
    }

    private enum Side { case left, right }

    /// Where a file of `category` is taken: its own building, or while it has none the leader's, or the
    /// landmark. The middle of that item; nil only when none of them is in `items`.
    public static func deliveryX(for category: Category, leader: Category?, items: [PlacedItem]) -> Double? {
        func building(_ c: Category?) -> PlacedItem? {
            items.first { if case .building(let placed, _) = $0.kind { return placed == c }; return false }
        }
        let target = building(category) ?? building(leader) ?? items.first { $0.kind == .landmark }
        return target.map { Double($0.x) + Double($0.width) / 2 }
    }

    /// Layout rules: the landmark stands in the centre with a plaza margin; the leader's building is directly
    /// to its right; the other levelled buildings alternate left/right outward in `Category.allCases` order.
    /// Houses go in the gaps between buildings, then alternately at both ends; relic monuments follow the
    /// houses; trees stand at the extreme ends. Gap 4, then 2, then drop houses, trees and relics (oldest
    /// first) until each side fits in `sceneWidth - 8`. The landmark and the buildings are never dropped.
    public static func compute(
        level: Int,
        buildingLevels: [Category: Int],
        leader: Category?,
        landmark: LandmarkAppearance,
        relics: [String],
        sceneWidth: Int,
        metrics: ArtMetrics
    ) -> [PlacedItem] {
        let level = clampLevel(level)
        func width(_ kind: PlacedKind) -> Int { max(0, metrics.width(of: kind, landmark: landmark)) }
        func building(_ c: Category) -> Slot {
            Slot(kind: .building(c, level: buildingLevels[c] ?? 0), role: .building, order: 0)
        }

        var leftB: [Slot] = []
        var rightB: [Slot] = []
        if let leader, (buildingLevels[leader] ?? 0) >= 1 { rightB.append(building(leader)) }
        var toLeft = true
        for c in Category.allCases where c != leader && (buildingLevels[c] ?? 0) >= 1 {
            if toLeft { leftB.append(building(c)) } else { rightB.append(building(c)) }
            toLeft.toggle()
        }

        // Houses: gaps between consecutive buildings on each side (not next to the landmark), nearest the
        // centre first, alternating sides; leftovers alternately at the ends.
        let leftGaps = max(0, leftB.count - 1)
        let rightGaps = max(0, rightB.count - 1)
        var gapOrder: [(Side, Int)] = []
        for i in 0..<max(leftGaps, rightGaps) {
            if i < leftGaps { gapOrder.append((.left, i)) }
            if i < rightGaps { gapOrder.append((.right, i)) }
        }
        var houseIndex = 0
        func house() -> Slot {
            defer { houseIndex += 1 }
            return Slot(kind: .house(variant: houseIndex % 3, tall: houseIndex % 4 >= 2), role: .house, order: houseIndex)
        }
        var leftGapSlots: [Int: Slot] = [:]
        var rightGapSlots: [Int: Slot] = [:]
        var remaining = houseCount(level: level)
        for (side, i) in gapOrder where remaining > 0 {
            if side == .left { leftGapSlots[i] = house() } else { rightGapSlots[i] = house() }
            remaining -= 1
        }

        // Outward sequence per side.
        func outward(_ bs: [Slot], _ gaps: [Int: Slot]) -> [Slot] {
            var out: [Slot] = []
            for (i, b) in bs.enumerated() {
                if i > 0, let h = gaps[i - 1] { out.append(h) }
                out.append(b)
            }
            return out
        }
        var left = outward(leftB, leftGapSlots)
        var right = outward(rightB, rightGapSlots)
        var endLeft = true
        while remaining > 0 {
            if endLeft { left.append(house()) } else { right.append(house()) }
            endLeft.toggle()
            remaining -= 1
        }
        endLeft = true
        for (i, id) in relics.enumerated() {
            let s = Slot(kind: .relic(id: id), role: .relic, order: i)
            if endLeft { left.append(s) } else { right.append(s) }
            endLeft.toggle()
        }
        endLeft = true
        for i in 0..<(level + 2) {
            let s = Slot(kind: .tree(variant: i % 3), role: .tree, order: i)
            if endLeft { left.append(s) } else { right.append(s) }
            endLeft.toggle()
        }

        let lmWidth = width(.landmark)
        let lmX = sceneWidth / 2 - lmWidth / 2
        let minEdge = sceneMargin
        let maxEdge = sceneWidth - sceneMargin

        func leftExtent(_ slots: [Slot], gap: Int) -> Int {
            var x = lmX - plazaMargin
            for (i, s) in slots.enumerated() { x -= width(s.kind) + (i > 0 ? gap : 0) }
            return x
        }
        func rightExtent(_ slots: [Slot], gap: Int) -> Int {
            var x = lmX + lmWidth + plazaMargin
            for (i, s) in slots.enumerated() { x += width(s.kind) + (i > 0 ? gap : 0) }
            return x
        }
        func fits(_ gap: Int) -> (left: Bool, right: Bool) {
            (leftExtent(left, gap: gap) >= minEdge, rightExtent(right, gap: gap) <= maxEdge)
        }

        var gap = 4
        if fits(4) != (true, true) { gap = 2 }

        func dropOne(from slots: inout [Slot]) -> Bool {
            for role in [Role.house, .tree] {
                if let idx = slots.indices.filter({ slots[$0].role == role }).max(by: { slots[$0].order < slots[$1].order }) {
                    slots.remove(at: idx)
                    return true
                }
            }
            if let idx = slots.indices.filter({ slots[$0].role == .relic }).min(by: { slots[$0].order < slots[$1].order }) {
                slots.remove(at: idx)
                return true
            }
            return false
        }
        while leftExtent(left, gap: gap) < minEdge, dropOne(from: &left) {}
        while rightExtent(right, gap: gap) > maxEdge, dropOne(from: &right) {}

        var items = [PlacedItem(kind: .landmark, x: lmX, width: lmWidth)]
        var x = lmX - plazaMargin
        for (i, s) in left.enumerated() {
            let w = width(s.kind)
            x -= w + (i > 0 ? gap : 0)
            items.append(PlacedItem(kind: s.kind, x: x, width: w))
        }
        x = lmX + lmWidth + plazaMargin
        for (i, s) in right.enumerated() {
            let w = width(s.kind)
            x += i > 0 ? gap : 0
            items.append(PlacedItem(kind: s.kind, x: x, width: w))
            x += w
        }
        return items.sorted { $0.x < $1.x }
    }
}
