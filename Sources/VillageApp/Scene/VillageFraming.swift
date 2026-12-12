import VillageCore

/// Preserve a dense inhabited strip, with unequal woodland margins at its ends.
/// Narrow displays sacrifice the margins before sacrificing essential buildings.
struct VillageFraming: Equatable {
    var sceneWidth: Int
    var left: Int
    var right: Int
    var townWidth: Int { sceneWidth-left-right }

    static func compute(width: Int, metrics: ArtMetrics) -> VillageFraming {
        let bases: [Category?] = [nil] + Category.allCases.map { Optional($0) }
        let finals = bases.map { LandmarkAppearance(stage:8,base:$0,accents:[]) }
        let hall = finals.map { metrics.width(of:.landmark,landmark:$0) }.max() ?? 0
        let complete = LandmarkAppearance(stage:8,base:nil,accents:[])
        let labs = Category.allCases.map { c in
            (1...8).map { metrics.width(of:.building(c,level:$0),landmark:complete) }.max() ?? 0
        }.sorted(by:>)
        let home = (0..<VillageLayout.houseVariantCount).flatMap { variant in
            [false,true].map { metrics.width(of:.house(variant:variant,tall:$0),landmark:complete) }
        }.max() ?? 0
        // Three widest labs can fall on either side. Keep room for at least one home per side.
        let minimum = hall + labs.prefix(3).reduce(0,+)*2 + home*2 + 8
        let desired = max(0,width*16/100)
        let budget = min(desired,max(0,width-minimum))
        let levels=Dictionary(uniqueKeysWithValues:Category.allCases.map { ($0,8) })
        func density(_ reserve: Int) -> Double {
            let townWidth=width-reserve
            let items=VillageLayout.compute(level:8,buildingLevels:levels,leader:.mystic,
                                           landmark:complete,relics:[],sceneWidth:townWidth,metrics:metrics)
            let composition=VillageComposition.compute(items:items,width:townWidth,level:8)
            let buildings=composition.placements.map(\.item)
                .filter { VillageComposition.isBuilding($0.kind) }.sorted { $0.x<$1.x }
            var occupied=0,end=0
            for item in buildings {
                occupied += max(0,item.x+item.width-max(end,item.x))
                end=max(end,item.x+item.width)
            }
            return Double(occupied)/Double(max(1,townWidth))
        }
        // A margin a few pixels too wide can discard a whole pair of houses.
        // Give those pixels back to the street rather than creating an empty lot.
        var selected=budget,best=density(budget)
        if best<0.91 && budget>0 {
            for reduction in 1...min(24,budget) {
                let candidate=budget-reduction,coverage=density(candidate)
                if coverage>best { selected=candidate;best=coverage }
                if coverage>=0.91 { break }
            }
        }
        let left = selected*5/8
        return VillageFraming(sceneWidth:width,left:left,right:selected-left)
    }

    func layout(level: Int, buildingLevels: [Category:Int], leader: Category?,
                landmark: LandmarkAppearance, relics: [String], metrics: ArtMetrics) -> [PlacedItem] {
        VillageLayout.compute(level:level,buildingLevels:buildingLevels,leader:leader,
                              landmark:landmark,relics:relics,sceneWidth:townWidth,metrics:metrics)
            .map { PlacedItem(kind:$0.kind,x:$0.x+left,width:$0.width) }
    }
}
