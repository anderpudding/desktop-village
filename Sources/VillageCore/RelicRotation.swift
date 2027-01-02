import Foundation

/// Which relic comes out next: newly found ones first, then every one once a round.
struct RelicRotation: Sendable {
    private var village: UUID?
    private var relics: [String] = []
    private var fresh: [String] = []
    private var round: [String] = []

    var isEmpty: Bool { relics.isEmpty }
    var hasFresh: Bool { !fresh.isEmpty }

    /// True when this is another village than before. What a village already has when it appears is not new.
    mutating func follow(_ new: [String], village: UUID) -> Bool {
        let changed = self.village != nil && self.village != village
        if self.village == village {
            fresh = fresh.filter(new.contains) + new.filter { !relics.contains($0) }
            round = round.filter(new.contains)
        } else {
            fresh = []
            round = []
        }
        self.village = village
        relics = new
        return changed
    }

    mutating func next(using rng: inout SeededRNG) -> String? {
        if !fresh.isEmpty { return fresh.removeFirst() }
        if round.isEmpty { round = relics.shuffled(using: &rng) }
        return round.popLast()
    }

    /// For a new relic whose outing was cut short before anyone saw it.
    mutating func putBack(_ id: String) {
        guard relics.contains(id), !fresh.contains(id) else { return }
        fresh.insert(id, at: 0)
    }
}
