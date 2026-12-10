import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

@Suite struct LandmarkTests {
    @Test func leaderTies() {
        let pts: [Category: Double] = [.art: 5, .tech: 5]
        #expect(Leader.leader(points: pts, previous: .tech) == .tech)
        #expect(Leader.leader(points: pts, previous: nil) == .art)
        #expect(Leader.leader(points: pts, previous: .music) == .art)
        #expect(Leader.leader(points: [.art: 0, .tech: 0], previous: .art) == nil)
        #expect(Leader.leader(points: [:], previous: nil) == nil)
        #expect(Leader.leader(points: [.art: 1, .tech: 5], previous: .art) == .tech)
    }

    @Test func landmarkAppearance() {
        #expect(Landmark.appearance(stage: 1, history: []) == LandmarkAppearance(stage: 1, base: nil, accents: []))
        #expect(Landmark.appearance(stage: 2, history: [.art, .tech, .art])
                == LandmarkAppearance(stage: 2, base: .art, accents: [.tech]))
        #expect(Landmark.appearance(stage: 2, history: [.art, .tech])
                == LandmarkAppearance(stage: 2, base: .tech, accents: [.art]))
        #expect(Landmark.appearance(stage: 3, history: [.music, .art, .music, .tech, .art, .mystic])
                == LandmarkAppearance(stage: 3, base: .art, accents: [.music, .tech, .mystic]))
    }

    @Test func seededRNGIsDeterministic() {
        var a = SeededRNG(seed: 42), b = SeededRNG(seed: 42), c = SeededRNG(seed: 43)
        let xs = (0..<5).map { _ in a.next() }
        #expect(xs == (0..<5).map { _ in b.next() })
        #expect(xs != (0..<5).map { _ in c.next() })
    }
}
