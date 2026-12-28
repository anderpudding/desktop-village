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
    public static let houseVariantCount = 8
    static let plazaMargin = 6
    static let sceneMargin = 4
    static let gap = 4, narrowGap = 2

    /// Houses by level 1...8 (out-of-range levels clamp).
    public static func houseCount(level: Int) -> Int {
        [3, 5, 8, 12, 18, 24, 32, 40][clampLevel(level) - 1]
    }

    public static func villagerCount(level: Int) -> Int {
        2 + 2 * clampLevel(level)
    }

    private static func clampLevel(_ level: Int) -> Int { min(max(level, 1), 8) }

    /// Where a file of `category` is taken: its own building, or while it has none the leader's, or the
    /// landmark. The index of that item; nil only when none of them is in `items`.
    public static func deliveryIndex(for category: Category, leader: Category?, items: [PlacedItem]) -> Int? {
        func building(_ c: Category?) -> Int? {
            items.firstIndex { if case .building(let placed, _) = $0.kind { return placed == c }; return false }
        }
        return building(category) ?? building(leader) ?? items.firstIndex { $0.kind == .landmark }
    }

    /// The middle of the item at `deliveryIndex`.
    public static func deliveryX(for category: Category, leader: Category?, items: [PlacedItem]) -> Double? {
        deliveryIndex(for: category, leader: leader, items: items).map { Double(items[$0].x) + Double(items[$0].width) / 2 }
    }

    /// Layout rules: the landmark stands in the centre with a plaza margin; the leader's building is directly
    /// to its right; the other levelled buildings alternate left/right outward in `Category.allCases` order.
    /// Houses alternate too, first in the gaps between the buildings, then at both ends; relic monuments follow,
    /// the best ones first; trees stand at the extreme ends.
    ///
    /// Where space is short, the gaps become narrower; then the trees go, then the relics from the least precious
    /// on. Dense late stages may use the entire frontage for buildings. The houses are only as many as there will be room for later, when everything
    /// else has grown, so a growing village never loses any. The landmark and the buildings always stay.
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

        var buildings: (left: [PlacedKind], right: [PlacedKind]) = ([], [])
        let levelled = Category.allCases.filter { (buildingLevels[$0] ?? 0) >= 1 }
        let ordered = alternating(levelled.filter { $0 != leader }.map { PlacedKind.building($0, level: buildingLevels[$0]!) })
        if let leader, levelled.contains(leader) { buildings.right = [.building(leader, level: buildingLevels[leader]!)] }
        buildings.left += ordered.left
        buildings.right += ordered.right

        let houseCount = min(houseCount(level: level), houseRoom(sceneWidth: sceneWidth, landmark: landmark, metrics: metrics))
        let houses = alternating((0..<houseCount).map(house))
        let monuments = alternating(bestFirst(relics).map { PlacedKind.relic(id: $0) })
        let trees = alternating((0..<(level + 2)).map { PlacedKind.tree(variant: $0 % 3) })

        // From the centre outward.
        var left = withHouses(houses.left, between: buildings.left) + monuments.left + trees.left
        var right = withHouses(houses.right, between: buildings.right) + monuments.right + trees.right

        let landmarkWidth = width(.landmark)
        let plaza = max(0, 7-level)
        let room = sideRoom(sceneWidth: sceneWidth, landmarkWidth: landmarkWidth, plaza: plaza)
        func total(_ side: [PlacedKind], gap: Int) -> Int {
            side.reduce(0) { $0 + width($1) } + gap * max(0, side.count - 1)
        }
        let preferredGap = [4,4,3,2,1,1,0,0][level-1]
        func residential(_ side: [PlacedKind]) -> [PlacedKind] {
            side.filter { switch $0 { case .building,.house:return true;default:return false } }
        }
        // Housing gets the available street frontage; monuments and trees yield
        // before we tighten an otherwise comfortable residential block.
        let gap = total(residential(left),gap:preferredGap) <= room.left
            && total(residential(right),gap:preferredGap) <= room.right ? preferredGap : 0
        while total(left, gap: gap) > room.left, dropOne(from: &left) {}
        while total(right, gap: gap) > room.right, dropOne(from: &right) {}

        let landmarkX = sceneWidth / 2 - landmarkWidth / 2
        var items = [PlacedItem(kind: .landmark, x: landmarkX, width: landmarkWidth)]
        var x = landmarkX - plaza
        for kind in left {
            x -= width(kind)
            items.append(PlacedItem(kind: kind, x: x, width: width(kind)))
            x -= gap
        }
        x = landmarkX + landmarkWidth + plaza
        for kind in right {
            items.append(PlacedItem(kind: kind, x: x, width: width(kind)))
            x += width(kind) + gap
        }
        return items.sorted { $0.x < $1.x }
    }

    private static func house(_ i: Int) -> PlacedKind {
        // Both alternating sides see all eight silhouettes and mixed heights.
        // The next block flips storeys, so long streets do not repeat an eight-house strip.
        let sequence: [(Int,Bool)] = [(0,false),(3,true),(5,true),(1,false),
            (6,false),(4,false),(2,true),(7,true),(4,true),(0,true),
            (7,false),(6,true),(1,true),(5,false),(3,false),(2,false)]
        let style = sequence[i % sequence.count]
        let tall = (i / sequence.count) % 2 == 0 ? style.1 : !style.1
        return .house(variant:style.0,tall:tall)
    }

    private static func alternating(_ kinds: [PlacedKind]) -> (left: [PlacedKind], right: [PlacedKind]) {
        (kinds.indices.filter { $0 % 2 == 0 }.map { kinds[$0] }, kinds.indices.filter { $0 % 2 == 1 }.map { kinds[$0] })
    }

    /// By grade, and among equals the one found last first. `relics` are in the order in which they were found.
    private static func bestFirst(_ relics: [String]) -> [String] {
        let ranked = relics.enumerated().map { (id: $1, grade: RelicGrade.ofRelic(id: $1), found: $0) }
        return ranked.sorted { ($0.grade, $0.found) > ($1.grade, $1.found) }.map(\.id)
    }

    /// One house in each gap between buildings, the others at the end.
    private static func withHouses(_ houses: [PlacedKind], between buildings: [PlacedKind]) -> [PlacedKind] {
        var rest = houses[...]
        var side: [PlacedKind] = []
        for building in buildings {
            if !side.isEmpty, let house = rest.popFirst() { side.append(house) }
            side.append(building)
        }
        return side + rest
    }

    /// How wide the things on each side of the landmark may be together.
    private static func sideRoom(sceneWidth: Int, landmarkWidth: Int, plaza: Int = plazaMargin) -> (left: Int, right: Int) {
        let x = sceneWidth / 2 - landmarkWidth / 2
        return (x - plaza - sceneMargin, sceneWidth - sceneMargin - plaza - landmarkWidth - x)
    }

    /// Reserve housing against the finished dense street. Props yield space first;
    /// the collection remains in the village even when a monument no longer fits.
    private static func houseRoom(sceneWidth: Int, landmark: LandmarkAppearance, metrics: ArtMetrics) -> Int {
        let all = Category.allCases
        func width(_ kind: PlacedKind) -> Int { max(0, metrics.width(of: kind, landmark: landmark)) }
        let landmarks = [landmark] + all.map { c in LandmarkAppearance(stage: 8, base: c, accents: all.filter { $0 != c }) }
        let room = sideRoom(sceneWidth: sceneWidth,
                            landmarkWidth: landmarks.map { metrics.width(of: .landmark, landmark: $0) }.max()!, plaza: 0)
        // At most three on a side: in the worst case, the widest ones.
        // Reserve against finished research art. A small current hall can trigger a
        // wider fallback sprite for a future level that is not actually displayed yet.
        let finished = LandmarkAppearance(stage: 8, base: landmark.base, accents: [])
        let buildings = all.map { c in
            (1...8).map { max(0, metrics.width(of: .building(c, level: $0), landmark: finished)) }.max()!
        }.sorted(by: >).prefix(3)
        var left = min(room.left, room.right) - buildings.reduce(0,+)
        var right = left
        for count in 0..<houseCount(level: 8) {
            let needed = width(house(count))
            if count % 2 == 0 { left -= needed } else { right -= needed }
            if min(left, right) < 0 { return count }
        }
        return houseCount(level: 8)
    }

    /// The outermost tree, or else the outermost relic. (The last one only goes where no house has room either.)
    private static func dropOne(from side: inout [PlacedKind]) -> Bool {
        func last(_ isOne: (PlacedKind) -> Bool) -> Int? { side.lastIndex(where: isOne) }
        guard let i = last({ if case .tree = $0 { true } else { false } })
                ?? last({ if case .relic = $0 { true } else { false } }) else { return false }
        side.remove(at: i)
        return true
    }
}
