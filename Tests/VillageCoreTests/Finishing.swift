import Foundation
@testable import VillageCore

extension Game {
    /// Throws the batch away and lets every study run its course.
    mutating func applyAndFinish(_ batch: DeletionBatch, calendar: Calendar,
                                 rng: inout some RandomNumberGenerator) -> [GameEvent] {
        apply(batch, now: batch.startedAt, calendar: calendar, rng: &rng)
            + completeStudies(now: batch.startedAt.addingTimeInterval(7200))
    }
}
