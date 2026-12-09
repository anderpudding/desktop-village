import Testing
import Foundation
@testable import VillageCore

private func item(identity: Int = 1) -> DeletedItem {
    DeletedItem(category: .tech, ext: "txt", sizeBytes: 10, isDirectory: false,
                createdAt: nil, modifiedAt: nil,
                nameFlags: NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false),
                identity: identity)
}

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func seoul() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return c
}

@Suite struct IntakeTests {
    @Test func duplicateWithin24h() {
        var f = DuplicateFilter()
        let a = f.admit(item(), at: t0)
        let b = f.admit(item(), at: t0.addingTimeInterval(23 * 3600))
        let c = f.admit(item(), at: t0.addingTimeInterval(25 * 3600))
        #expect(a)
        #expect(!b)
        #expect(c)
    }

    @Test func batcherQuietWindow() {
        var b = DeletionBatcher()
        b.add([item(identity: 1), item(identity: 2), item(identity: 3)], at: t0)
        b.add([item(identity: 4), item(identity: 5)], at: t0.addingTimeInterval(1))
        let early = b.flush(now: t0.addingTimeInterval(2.5))
        #expect(early == nil)
        let batch = b.flush(now: t0.addingTimeInterval(3.1))
        #expect(batch?.items.count == 5)
        #expect(batch?.startedAt == t0)
        let again = b.flush(now: t0.addingTimeInterval(10))
        #expect(again == nil)
    }

    @Test func dailyCounterRollsOverMidBatch() {
        let cal = seoul()
        var c = DailyCounter()
        let d1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 23, minute: 59, second: 59))!
        let d2 = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0, minute: 0, second: 1))!
        let n1 = c.next(at: d1, calendar: cal)
        let n2 = c.next(at: d1, calendar: cal)
        #expect(n1 == 1)
        #expect(n2 == 2)
        #expect(c.day == "2026-12-09")
        let n3 = c.next(at: d2, calendar: cal)
        #expect(n3 == 1)
        #expect(c.day == "2026-12-10")
    }

    @Test func dailyCounterClockBackwards() {
        let cal = seoul()
        var c = DailyCounter()
        let d10 = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        let d09 = cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))!
        for _ in 0..<5 { _ = c.next(at: d10, calendar: cal) }
        let back = c.next(at: d09, calendar: cal)
        #expect(back == 1)
    }
}
