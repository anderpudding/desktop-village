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

    public init(_ state: GameState, in language: Language = L10n.language) {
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
            return Research(
                category: category,
                name: category.name(in: language),
                level: L10n.t(.level, "\(village.buildingLevel(category))", in: language),
                points: Self.points(points, in: language),
                next: left.map { L10n.t(.toNextLevel, Self.remaining($0, in: language), in: language) }
                    ?? L10n.t(.topLevel, in: language))
        }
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
