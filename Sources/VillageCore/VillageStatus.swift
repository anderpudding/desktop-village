import Foundation

/// How the growing village is doing, in words.
public struct VillageStatus: Equatable, Sendable {
    public struct Research: Equatable, Sendable {
        public var category: Category
        public var name: String
        public var level: String
        public var points: String
        public var next: String
    }

    public var stage: String
    public var level: String
    public var next: String
    public var research: [Research]

    public init(_ state: GameState, now: Date = Date(), in language: Language = L10n.language) {
        let village = state.villages.first { $0.id == state.activeVillageID } ?? Village(region: .meadow)
        stage = L10n.villageStage(village.level, in: language)
        level = L10n.t(.level, "\(village.level)", in: language)
        if let left = Progression.pointsToNextVillageLevel(totalPoints: village.totalPoints) {
            next = L10n.t(.toNextStage, Self.remaining(left, in: language), in: language)
        } else {
            next = L10n.t(state.expeditionWaiting ? .expeditionWaiting : .topLevel, in: language)
        }
        research = Category.allCases.map { category in
            let points = village.points[category] ?? 0
            let left = Progression.pointsToNextBuildingLevel(points: points)
            // Never more than the whole study: its start can lie ahead if the clock was set back.
            let studying = village.studies[category].map {
                Self.studying(min($0.endsAt.timeIntervalSince(now), $0.duration), in: language)
            }
            return Research(
                category: category,
                name: category.name(in: language),
                level: L10n.t(.level, "\(village.buildingLevel(category))", in: language),
                points: Self.points(points, in: language),
                next: studying
                    ?? left.map { L10n.t(.toNextLevel, Self.remaining($0, in: language), in: language) }
                    ?? L10n.t(.topLevel, in: language))
        }
    }

    /// Minutes are rounded up, so that a wait is never promised shorter than it is.
    static func studying(_ left: TimeInterval, in language: Language) -> String {
        guard left > 60 else { return L10n.t(.studyingSoon, in: language) }
        let total = Int((left / 60).rounded(.up))
        let (hours, minutes) = (total / 60, total % 60)
        if hours == 0 { return L10n.t(.studyingMinutes, "\(minutes)", in: language) }
        if minutes == 0 { return L10n.t(.studyingHours, "\(hours)", in: language) }
        return L10n.t(.studyingHoursMinutes, "\(hours)", "\(minutes)", in: language)
    }

    /// Points come in tenths but add up inexactly, hence the nudges before rounding.
    static func points(_ value: Double, in language: Language) -> String {
        text((value * 10 + 1e-6).rounded(.down) / 10, in: language)
    }

    static func remaining(_ value: Double, in language: Language) -> String {
        text((value * 10 - 1e-6).rounded(.up) / 10, in: language)
    }

    private static func text(_ value: Double, in language: Language) -> String {
        let number = value.formatted(
            .number.precision(.fractionLength(0...1)).locale(Locale(identifier: "en_US")))
        return L10n.t(value == 1 ? .point : .points, number, in: language)
    }
}
