import CoreGraphics
import VillageCore

/// Visit addresses follow composed house positions and reject doors hidden by a frontage.
struct VillageEntrances {
    struct Entry {
        var address: TownEntrance
        var kind: PlacedKind
        var buildingX: Int
        var height: Int
        var rounded: Bool
    }
    let entries: [Entry]

    init(_ content: Backdrop.Content, art: ArtProvider) {
        let placements = VillageComposition.compute(items:content.items,width:content.width,
                                                     level:content.landmark.stage).drawOrder
        var owner = [Int](repeating:-1,count:content.width*7)
        var candidates: [Entry] = []
        for p in placements {
            if case .tree = p.item.kind { continue }
            let image = art.image(for:p.item.kind,landmark:content.landmark)
            let g = PixelCanvas(width:image.width,height:image.height);g.draw(image,x:0,y:0)
            for y in 0..<min(7,image.height) { for x in 0..<image.width {
                let xx = p.item.x+x
                if xx>=0 && xx<content.width && g.color(x,y) != nil { owner[y*content.width+xx] = p.sourceIndex }
            } }
            if let door = art.entrance(for:p.item.kind,landmark:content.landmark) {
                let kind: TownEntrance.Kind
                if case .house = p.item.kind { kind = .home } else { kind = .research }
                candidates.append(.init(address:.init(id:p.sourceIndex,x:Double(p.item.x+door.x),kind:kind),
                                        kind:p.item.kind,buildingX:p.item.x,height:door.height,rounded:door.rounded))
            }
        }
        entries = candidates.filter { entry in
            let x = Int(entry.address.x)
            return x>=2 && x+2<content.width && (0..<entry.height).allSatisfy { y in
                ((x-2)...(x+2)).allSatisfy { owner[y*content.width+$0] == entry.address.id }
            }
        }.sorted { $0.address.id<$1.address.id }
    }

    static func openDoor(sky: SkyPhase, height: Int, rounded: Bool = false) -> CGImage {
        let g = PixelCanvas(width:5,height:height)
        g.rect(0,0,5,rounded ? height-1 : height,0x4c3740)
        if rounded { g.rect(1,height-1,3,1,0x4c3740) }
        g.rect(1,0,3,height-1,0x3e3439)
        g.set(4,height-4,0xd8b77b)
        return HourLight.of(sky).lit(g.image())
    }
}
