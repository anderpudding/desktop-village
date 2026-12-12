import VillageCore

/// Visual pairing on the same flat baseline. Simulation addresses remain on the
/// original research buildings; only non-interactive houses move a few pixels.
struct VillageComposition: Equatable {
    struct Placement: Equatable {
        var item: PlacedItem
        var sourceIndex: Int
        var isRear = false
    }
    var placements: [Placement]
    var drawOrder: [Placement] {
        placements.filter(\.isRear) + placements.filter { !$0.isRear }
    }

    static func compute(items: [PlacedItem], width: Int, level: Int = 4) -> VillageComposition {
        var result = items.enumerated().map { Placement(item:$0.element,sourceIndex:$0.offset) }
        var paired = Set<Int>()
        // A tall rear roof peeks over a shorter frontage whenever the local spacing allows it.
        let houses = items.indices.filter { if case .house = items[$0].kind { true } else { false } }
            .sorted { a,b in
                func tall(_ index: Int) -> Int { if case .house(_,let tall) = items[index].kind { return tall ? 1 : 0 };return 0 }
                return tall(a)==tall(b) ? a<b : tall(a)>tall(b)
            }
        for index in houses where !paired.contains(index) {
            let house = result[index].item
            let candidates = items.indices.filter {
                $0 != index && !paired.contains($0) && isBuilding(items[$0].kind)
            }.sorted {
                let a=abs(items[$0].x+items[$0].width/2-house.x-house.width/2)
                let b=abs(items[$1].x+items[$1].width/2-house.x-house.width/2)
                return a==b ? $0<$1 : a<b
            }
            for frontIndex in candidates {
                let front = result[frontIndex].item
                let overlap = max(2,min(8,max(4,house.width/4))-max(0,min(8,level)-4))
                let left = house.x+house.width/2 < front.x+front.width/2
                let x = left ? front.x-house.width+overlap : front.x+front.width-overlap
                guard x>=0 && x+house.width<=width && abs(x-house.x)<=18 else { continue }
                let candidate = PlacedItem(kind:house.kind,x:x,width:house.width)
                // This pair owns its interval: no third building, prop or second partner enters it.
                guard !result.indices.contains(where: {
                    $0 != index && $0 != frontIndex && intersects(candidate,result[$0].item)
                }) else { continue }
                result[index].item = candidate
                result[index].isRear = true
                paired.insert(index); paired.insert(frontIndex)
                break
            }
        }
        return VillageComposition(placements:result)
    }

    static func isBuilding(_ kind: PlacedKind) -> Bool {
        switch kind { case .landmark,.building,.house:return true;default:return false }
    }

    static func intersects(_ a: PlacedItem,_ b: PlacedItem) -> Bool {
        a.x<b.x+b.width && b.x<a.x+a.width
    }

    static func rearColor(_ color: RGB) -> RGB {
        Pal.lights.contains(color) ? color : mix(color,0xa5a5b1,0.10)
    }
}
