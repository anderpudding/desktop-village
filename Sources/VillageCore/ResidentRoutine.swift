/// Daily habits change destinations and indoor holds, while preserving the town's quiet pace.
public struct ResidentRoutine: Equatable, Sendable {
    public let sky: SkyPhase
    public init(sky: SkyPhase) { self.sky=sky }

    // A mixed cycle guarantees occasional errands outside the preferred destination.
    func destination(at index: Int) -> TownEntrance.Kind {
        let cycle: [TownEntrance.Kind]
        switch sky {
        case .dawn: cycle = [.home,.research]
        case .day: cycle = [.research,.research,.home,.research]
        case .sunset: cycle = [.home,.research,.home]
        case .night: cycle = [.home,.home,.research,.home,.home]
        }
        return cycle[index % cycle.count]
    }

    func visitorLimit(population: Int) -> Int {
        let outside = max(2,(population*3+3)/4)
        let limit: Int
        switch sky { case .dawn,.day: limit=2;case .sunset: limit=3;case .night: limit=4 }
        return min(limit,max(0,population-outside))
    }

    func indoorTime(for kind: TownEntrance.Kind) -> ClosedRange<Double> {
        switch (sky,kind) {
        case (.dawn,.home): return 10...16
        case (.dawn,.research): return 8...12
        case (.day,.home): return 6...10
        case (.day,.research): return 8...14
        case (.sunset,.home): return 14...22
        case (.sunset,.research): return 6...10
        case (.night,.home): return 24...38
        case (.night,.research): return 6...10
        }
    }

    var startInterval: ClosedRange<Double> {
        switch sky {
        case .dawn: return 16...24
        case .day: return 14...20
        case .sunset: return 16...22
        case .night: return 12...18
        }
    }

    var residentCooldown: ClosedRange<Double> {
        switch sky {
        case .dawn,.sunset: return 40...65
        case .day: return 35...60
        case .night: return 60...85
        }
    }
}
