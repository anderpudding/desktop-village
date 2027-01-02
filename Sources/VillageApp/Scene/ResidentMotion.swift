import VillageCore

/// Gait follows distance, so changing the frame rate cannot make feet skate in place.
struct ResidentMotion {
    private var positions: [Int:Double] = [:]
    private var distances: [Int:Double] = [:]

    mutating func pose(for v: VillagerState, time: Double, reducedMotion: Bool,
                       pullsRelic: Bool = false) -> ResidentPose {
        let last = positions.updateValue(v.x,forKey:v.id) ?? v.x
        // A resize may relocate a resident; it must not advance a hundred strides.
        let moved = min(4,abs(v.x-last))
        if v.isWalking { distances[v.id,default:Double(v.id % 4)*2.5] += moved }
        let beat = reducedMotion ? 1 : Int(distances[v.id,default:Double(v.id % 4)*2.5] / 2.5) % 4
        let gait = [0,1,2,1][beat]
        if v.carrying != nil {
            return v.carryingBundle ? [.pullA,.pullPassing,.pullB][v.isWalking ? gait : 1]
                                    : [.carryA,.carryPassing,.carryB][v.isWalking ? gait : 1]
        }
        if v.relic != nil {
            return pullsRelic ? [.pullA,.pullPassing,.pullB][v.isWalking ? gait : 1]
                              : [.carryA,.carryPassing,.carryB][v.isWalking ? gait : 1]
        }
        if let visit = v.visit, visit.phase == .entering || visit.phase == .exiting || visit.phase == .inside {
            if reducedMotion { return .doorBack }
            let t = visit.elapsed
            if visit.phase == .entering {
                if t<0.25 { return .idle };if t<0.6 { return .doorTurn };if t<0.9 { return .doorBack }
                return t<1.15 ? .doorHalf : .doorSliver
            }
            if visit.phase == .exiting {
                if t<0.4 { return .doorSliver };if t<0.65 { return .doorHalf };if t<0.9 { return .doorBack }
                return t<1.2 ? .doorTurn : .idle
            }
            return .doorBack
        }
        if v.isWalking { return [.walkA,.passing,.walkB][gait] }
        guard !reducedMotion else { return .idle }
        if let meeting = v.encounter {
            let t = meeting.elapsed
            if meeting.showsRelic { return (1.3..<1.7).contains(t) ? .nod : .idle }
            if meeting.isInitiator {
                if (0.2..<0.8).contains(t) { return .greet }
                if (1.35..<1.95).contains(t) { return .talk }
                if (2.15..<2.45).contains(t) { return .nod }
            } else {
                if (0.85..<1.2).contains(t) { return .nod }
                if (2.0..<2.55).contains(t) { return .talk }
            }
            return .idle
        }
        let t = time + Double(v.id)*1.73
        if (0.16...0.84).contains(v.pastimeProgress) {
            switch v.pastime {
            case .lookAround: return .look
            case .read: return Int(t / 1.4) % 3 == 0 ? .turnPage : .read
            case .tend: return Int(t / 1.1) % 3 == 0 ? .liftSprig : .tend
            case .pause: break
            }
        }
        return t.truncatingRemainder(dividingBy:5.3+Double(v.id%5)*0.41) < 0.12 ? .blink : .idle
    }

    mutating func keep(_ ids: [Int]) {
        let alive = Set(ids)
        positions = positions.filter { alive.contains($0.key) }
        distances = distances.filter { alive.contains($0.key) }
    }
}
