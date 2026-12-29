import Testing
import Foundation
@testable import VillageCore

private typealias Category = VillageCore.Category

private func seoul() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return c
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 14, _ min: Int = 0) -> Date {
    seoul().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

private let none = NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false)
private let wed = date(2026, 3, 11, 14)

private func item(ext: String = "xyz", size: Int64 = 10, dir: Bool = false,
                  created: Date? = nil, modified: Date? = nil, flags: NameFlags = none,
                  category: Category = .mystic) -> DeletedItem {
    DeletedItem(category: category, ext: ext, sizeBytes: size, isDirectory: dir,
                createdAt: created, modifiedAt: modified, nameFlags: flags, identity: 1)
}

private func ctx(_ i: DeletedItem?, at: Date = wed, batch: Int = 1) -> RelicContext {
    RelicContext(item: i, batchSize: batch, deletedAt: at, calendar: seoul())
}

private func fires(_ id: String, _ c: RelicContext) -> Bool {
    RelicCatalog.relic(id: id)!.condition(c)
}

/// RNG whose every draw is 0, so every chance > 0 succeeds.
private struct AlwaysZero: RandomNumberGenerator {
    mutating func next() -> UInt64 { 0 }
}

@Suite struct RelicTests {
    @Test func catalogShape() {
        let all = RelicCatalog.all
        #expect(all.count == 30)
        #expect(Set(all.map(\.id)).count == 30)
        for g in RelicGrade.allCases {
            let expected = [RelicGrade.common: 14, .rare: 9, .epic: 5, .legendary: 2][g]!
            #expect(all.filter { $0.grade == g }.count == expected)
        }
        for r in all {
            #expect(!r.nameKo.isEmpty && !r.nameEn.isEmpty && !r.descKo.isEmpty && !r.descEn.isEmpty)
            #expect(r.chance > 0 && r.chance <= 1)
        }
        #expect(RelicGrade.common < RelicGrade.legendary)
    }

    @Test func pinnedRelics() {
        func pin(_ id: String, _ g: RelicGrade, _ chance: Double, _ ko: String) {
            let r = RelicCatalog.relic(id: id)
            #expect(r?.grade == g)
            #expect(r?.chance == chance)
            #expect(r?.nameKo == ko)
        }
        pin("ancient_scroll", .rare, 0.25, "고대의 두루마리")
        pin("giants_burden", .rare, 0.3, "거인의 짐")
        pin("endless_manuscript", .epic, 0.5, "끝나지 않는 원고")
        pin("empty_box", .common, 0.5, "빈 상자")
        pin("new_year_bell", .legendary, 1.0, "새해의 종")
        pin("great_cleanup", .epic, 1.0, "대청소 기념비")
        #expect(RelicCatalog.relic(id: RelicCatalog.expeditionSupplyID)?.grade == .rare)
        #expect(RelicCatalog.relic(id: "expedition_supplies")?.isGrantedOnly == true)
        #expect(RelicCatalog.all.filter(\.isGrantedOnly).count == 1)
        #expect(RelicCatalog.relic(id: "nope") == nil)

        // ancient_scroll: 5 years = 5 * 365.25 days from deletedAt
        let five: TimeInterval = 5 * 365.25 * 86_400
        let over = item(created: wed.addingTimeInterval(-five - 1))
        let under = item(created: wed.addingTimeInterval(-five + 1))
        #expect(fires("ancient_scroll", ctx(over)))
        #expect(!fires("ancient_scroll", ctx(under)))
        #expect(fires("ancient_scroll", ctx(item(created: nil, modified: wed.addingTimeInterval(-five - 1)))))
        // created takes precedence over modified
        #expect(!fires("ancient_scroll", ctx(item(created: wed, modified: wed.addingTimeInterval(-five - 1)))))
        #expect(!fires("ancient_scroll", ctx(item())))

        #expect(fires("giants_burden", ctx(item(size: 1_073_741_824))))
        #expect(!fires("giants_burden", ctx(item(size: 1_073_741_823))))

        func flags(_ n: Int) -> NameFlags { NameFlags(finalCount: n, isScreenshot: false, isUntitled: false, hasCopyMarker: false) }
        #expect(fires("endless_manuscript", ctx(item(flags: flags(2)))))
        #expect(!fires("endless_manuscript", ctx(item(flags: flags(1)))))

        #expect(fires("empty_box", ctx(item(size: 0))))
        #expect(!fires("empty_box", ctx(item(size: 0, dir: true))))
        #expect(!fires("empty_box", ctx(item(size: 1))))

        #expect(fires("new_year_bell", ctx(item(), at: date(2027, 1, 1, 0, 0))))
        #expect(fires("new_year_bell", ctx(item(), at: date(2027, 1, 1, 0, 59))))
        #expect(!fires("new_year_bell", ctx(item(), at: date(2027, 1, 1, 1, 0))))
        #expect(!fires("new_year_bell", ctx(item(), at: date(2027, 1, 2, 0, 30))))

        #expect(fires("great_cleanup", ctx(nil, batch: 101)))
        #expect(!fires("great_cleanup", ctx(nil, batch: 100)))
        #expect(!fires("great_cleanup", ctx(item(), batch: 101)))
    }

    @Test func freeRelicsSpotChecks() {
        #expect(fires("sunday_picnic", ctx(item(), at: date(2026, 3, 15))))
        #expect(!fires("sunday_picnic", ctx(item())))
        #expect(fires("leap_day_star", ctx(item(), at: date(2028, 2, 29))))
        #expect(fires("friday_13th_phantom", ctx(item(), at: date(2026, 11, 13))))
        #expect(!fires("friday_13th_phantom", ctx(item(), at: date(2026, 11, 20))))
        #expect(fires("dragons_hoard", ctx(item(size: 10 * 1_073_741_824))))
        #expect(fires("treasure_chest", ctx(item(ext: "zip", size: 600_000_000))))
        #expect(!fires("treasure_chest", ctx(item(ext: "txt", size: 600_000_000))))
    }

    @Test func neutralItemFiresNothingFree() {
        // Every chance passes (rng == 0), so this checks conditions only.
        for category in Category.allCases {
            let neutral = item(category: category)
            for r in RelicCatalog.all where r.id != "great_cleanup" && !r.isGrantedOnly {
                #expect(!r.condition(ctx(neutral)), "\(r.id) fired on neutral item")
            }
        }
        let batch = DeletionBatch(items: Array(repeating: item(), count: 101), startedAt: wed)
        var rng = AlwaysZero()
        let find = RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)
        #expect(find?.id == "great_cleanup")
        let small = DeletionBatch(items: Array(repeating: item(), count: 100), startedAt: wed)
        #expect(RelicRoller.roll(batch: small, alreadyFound: [], calendar: seoul(), rng: &rng) == nil)
        // Item-level and batch-level conditions over all relics: only great_cleanup on the batch context.
        let firing = RelicCatalog.all.filter { $0.condition(ctx(nil, batch: 101)) }.map(\.id)
        #expect(firing == ["great_cleanup"])
    }

    @Test func rollerRespectsFound() {
        let batch = DeletionBatch(items: Array(repeating: item(), count: 101), startedAt: wed)
        var rng = SeededRNG(seed: 1)
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)?.id == "great_cleanup")
        #expect(RelicRoller.roll(batch: batch, alreadyFound: ["great_cleanup"], calendar: seoul(), rng: &rng) == nil)
    }

    @Test func rollerNeverReturnsGrantedOnly() {
        var rng = AlwaysZero()
        let batch = DeletionBatch(items: [item()], startedAt: wed)
        let find = RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)
        #expect(find?.id != "expedition_supplies")
    }

    @Test func rollerMaxOnePerBatch() {
        let midnight = date(2027, 1, 1, 0, 5)
        let batch = DeletionBatch(items: Array(repeating: item(), count: 101), startedAt: midnight)
        var rng = SeededRNG(seed: 7)
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)?.id == "new_year_bell")
    }

    @Test func newYearRelicUsesEachFilesArrivalTime() throws {
        let midnight = date(2027, 1, 1, 0)
        var batcher = DeletionBatcher()
        batcher.add([item()], at: midnight.addingTimeInterval(-1))
        batcher.add([item()], at: midnight.addingTimeInterval(0.5))
        let pending = batcher.flush(now: midnight.addingTimeInterval(3))
        let batch = try #require(pending)
        var rng = AlwaysZero()
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)?.id == "new_year_bell")
    }

    @Test func aRelicBelongsToTheFileThatHeldIt() {
        var rng = AlwaysZero()
        let batch = DeletionBatch(items: [item(category: .art), item(category: .art), item(size: 0, category: .mystic)],
                                  startedAt: wed)
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)
                == RelicFind(id: "empty_box", category: .mystic))
    }

    @Test func aRelicOfTheWholeBatchGoesToTheLargestCategory() {
        func find(_ tech: Int, _ art: Int) -> RelicFind? {
            var rng = AlwaysZero()
            let files = Array(repeating: item(category: .tech), count: tech) + Array(repeating: item(category: .art), count: art)
            return RelicRoller.roll(batch: DeletionBatch(items: files, startedAt: wed), alreadyFound: [],
                                    calendar: seoul(), rng: &rng)
        }
        #expect(find(61, 60) == RelicFind(id: "great_cleanup", category: .tech))
        #expect(find(60, 60) == RelicFind(id: "great_cleanup", category: .art))   // a tie: declaration order
    }

    @Test func rollerHonorsChance() {
        // Always-max RNG: nothing with chance < 1 succeeds.
        struct AlwaysMax: RandomNumberGenerator { mutating func next() -> UInt64 { .max } }
        var rng = AlwaysMax()
        let batch = DeletionBatch(items: [item(size: 0)], startedAt: wed)
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng) == nil)
        var zero = AlwaysZero()
        #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &zero)?.id == "empty_box")
    }

    @Test func rollsOncePerMatchingFile() {
        // First draw fails (max), every later draw succeeds (0).
        struct FailThenPass: RandomNumberGenerator {
            var calls = 0
            mutating func next() -> UInt64 { defer { calls += 1 }; return calls == 0 ? .max : 0 }
        }
        let empty = item(size: 0) // only empty_box (chance 0.5) matches this
        var two = FailThenPass()
        let both = DeletionBatch(items: [empty, empty], startedAt: wed)
        #expect(RelicRoller.roll(batch: both, alreadyFound: [], calendar: seoul(), rng: &two)?.id == "empty_box")
        var one = FailThenPass()
        let single = DeletionBatch(items: [empty], startedAt: wed)
        #expect(RelicRoller.roll(batch: single, alreadyFound: [], calendar: seoul(), rng: &one) == nil)
    }

    @Test func everyRelicHasAStory() throws {
        #expect(Set(RelicStories.all.keys) == Set(RelicCatalog.all.map(\.id)))
        for relic in RelicCatalog.all {
            let ko = try #require(relic.story(in: .ko)), en = try #require(relic.story(in: .en))
            #expect(ko.hasSuffix("요.") && !ko.contains("니다"), "\(ko)")
            #expect(!ko.contains("  ") && !en.contains("  "))
            #expect(!en.contains { ("가"..."힣").contains($0) })
            // No story gives away another relic.
            for other in RelicCatalog.all where other.id != relic.id {
                #expect(!ko.contains(other.nameKo) && !en.contains(other.nameEn), "\(relic.id) names \(other.id)")
            }
        }
    }
}
