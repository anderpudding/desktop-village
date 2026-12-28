import Foundation
import VillageCore

/// Which categories show that they are being studied.
struct StudySigns {
    private(set) var showing: Set<Category> = []
    private var village: UUID?
    private var studies: [Category: Date] = [:]

    /// The studies of the village on screen, by when they began. Returns those that ended since the last call;
    /// none when `village` is another one than before.
    mutating func follow(village: UUID?, studies: [Category: Date]) -> [Category] {
        guard village == self.village else {
            self = StudySigns()
            self.village = village
            self.studies = studies
            return []
        }
        let ended = Category.allCases.filter { self.studies[$0] != nil && studies[$0] != self.studies[$0] }
        showing.subtract(ended)
        self.studies = studies
        return ended
    }

    /// Turns on the signs whose files are no longer on their way.
    mutating func light(inTransit: Set<Category>) {
        showing.formUnion(Set(studies.keys).subtracting(inTransit))
    }
}
