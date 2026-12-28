import Foundation
import VillageCore

/// A resident is a cause of warm light, not a synchronized window animation.
/// Keep this state outside the cached backdrop and freeze it with ambient motion.
struct ResidentWindowWarmth {
    static let riseSeconds = 4.0, fallSeconds = 5.0
    private var amounts: [Int:Double] = [:]

    var values: [Int:Double] { amounts.mapValues { $0*$0*(3-2*$0) } }

    mutating func advance(dt: Double, residents: [VillagerState], reducedMotion: Bool) {
        let occupied = Set(residents.compactMap { v -> Int? in
            guard let visit=v.visit,visit.phase == .entering || visit.phase == .inside else { return nil }
            return visit.entranceID
        })
        advance(dt:dt,occupied:occupied,reducedMotion:reducedMotion)
    }

    mutating func advance(dt: Double, occupied: Set<Int>, reducedMotion: Bool) {
        guard !reducedMotion,dt.isFinite,dt>0 else { return }
        for owner in Set(amounts.keys).union(occupied) {
            let old=amounts[owner,default:0]
            let value=occupied.contains(owner) ? min(1,old+dt/Self.riseSeconds) : max(0,old-dt/Self.fallSeconds)
            if value>0 { amounts[owner]=value } else { amounts.removeValue(forKey:owner) }
        }
    }
}
