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

    @Test func duplicateFilterStaysFastOnABulkDelete() {
        let growth = growth(from: 500, to: 2000) { n in
            var f = DuplicateFilter()
            var admitted = 0
            for i in 0..<n where f.admit(item(identity: i), at: t0.addingTimeInterval(Double(i) / 1000)) { admitted += 1 }
            #expect(admitted == n)
        }
        #expect(growth < 10)   // 4 would be in step with the files, 16 their square
    }

    @Test func duplicateFilterForgetsOldFiles() {
        var f = DuplicateFilter()
        for i in 0..<100 { _ = f.admit(item(identity: i), at: t0) }
        _ = f.admit(item(identity: 1000), at: t0.addingTimeInterval(3600))
        #expect(f.count == 101)
        _ = f.admit(item(identity: 1001), at: t0.addingTimeInterval(86_400 + 1))
        #expect(f.count == 2)
    }

    /// Between prunes an expired entry is still in memory, but no longer blocks its file.
    @Test func expiredDuplicateIsAdmittedBetweenPrunes() {
        var f = DuplicateFilter()
        _ = f.admit(item(identity: 1), at: t0.addingTimeInterval(1))
        _ = f.admit(item(identity: 2), at: t0.addingTimeInterval(86_400))   // prunes; 1 has a second to go
        #expect(f.count == 2)
        let again = f.admit(item(identity: 1), at: t0.addingTimeInterval(86_402))
        #expect(again)
    }

    @Test func clockSetBackDoesNotStopPruning() {
        var f = DuplicateFilter()
        let later = t0.addingTimeInterval(30 * 86_400)
        _ = f.admit(item(identity: 1), at: later)
        _ = f.admit(item(identity: 2), at: t0)
        _ = f.admit(item(identity: 3), at: t0.addingTimeInterval(86_400 + 1))
        #expect(f.count == 2)   // 2 has expired; 1 is in the future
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

    @Test func clockSetBackDoesNotStrandABatch() {
        var b = DeletionBatcher()
        b.add([item(identity: 1)], at: t0)
        let batch = b.flush(now: t0.addingTimeInterval(-3600))
        #expect(batch?.items.count == 1)
    }

    @Test func clockSetBackMidBatchLosesNothing() {
        var b = DeletionBatcher()
        b.add([item(identity: 1)], at: t0)
        b.add([item(identity: 2)], at: t0.addingTimeInterval(-3600))
        let batch = b.flush(now: t0.addingTimeInterval(-3599))
        #expect(batch?.items.count == 2)
    }

    @Test func continuousStreamIsScoredAtLeastEvery30Seconds() {
        var b = DeletionBatcher()
        var sizes: [Int] = []
        var last = 0
        for second in 0...100 {
            let now = t0.addingTimeInterval(Double(second))
            b.add([item(identity: second)], at: now)
            if let batch = b.flush(now: now) {
                sizes.append(batch.items.count)
                #expect(second - last <= 31)
                last = second
            }
        }
        #expect(sizes == [31, 31, 31])   // the rest, seconds 93 to 100, is still to come
        let rest = b.flush(now: t0.addingTimeInterval(102))
        #expect(rest?.items.count == 8)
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

private func file(_ identity: Int, _ category: VillageCore.Category) -> DeletedItem {
    var i = item(identity: identity)
    i.category = category
    return i
}

@Suite struct DeletionIntakeTests {
    @Test func aFileIsShownAtOnceAndScoredLater() {
        var intake = DeletionIntake()
        let shown = intake.take([file(1, .art), file(2, .music)], at: t0, paused: false)
        #expect(shown == [.art, .music])
        let r1 = intake.flush(now: t0.addingTimeInterval(1))
        #expect(r1 == nil)
        let batch = intake.flush(now: t0.addingTimeInterval(2.1))
        #expect(batch?.items.map(\.category) == [.art, .music])
    }

    /// One user action can arrive in several callbacks.
    @Test func aSplitBurstIsShownOnceAndScoredOnceTogether() {
        var intake = DeletionIntake()
        var shown: [VillageCore.Category] = []
        for n in 0..<10 {
            let part = (0..<100).map { file(n * 100 + $0, .tech) }
            shown += intake.take(part, at: t0.addingTimeInterval(Double(n) * 0.3), paused: false)
        }
        #expect(shown.count == 1000)
        let batch = intake.flush(now: t0.addingTimeInterval(10))
        #expect(batch?.items.count == 1000)
        let r2 = intake.flush(now: t0.addingTimeInterval(20))
        #expect(r2 == nil)
    }

    @Test func aDuplicateIsNeitherShownNorScored() {
        var intake = DeletionIntake()
        _ = intake.take([file(1, .art)], at: t0, paused: false)
        _ = intake.flush(now: t0.addingTimeInterval(3))
        let r3 = intake.take([file(1, .art)], at: t0.addingTimeInterval(10), paused: false)
        #expect(r3 == [])
        let r4 = intake.flush(now: .distantFuture)
        #expect(r4 == nil)
    }

    @Test func whatIsTakenWhilePausedIsNeitherShownNorScored() {
        var intake = DeletionIntake()
        let r5 = intake.take([file(1, .art)], at: t0, paused: true)
        #expect(r5 == [])
        let r6 = intake.flush(now: .distantFuture)
        #expect(r6 == nil)
    }

    /// Shown before the pause, so it must count.
    @Test func whatWasShownBeforeAPauseIsStillScored() {
        var intake = DeletionIntake()
        _ = intake.take([file(1, .art)], at: t0, paused: false)
        _ = intake.take([file(2, .art)], at: t0.addingTimeInterval(1), paused: true)
        let r7 = intake.flush(now: .distantFuture)
        #expect(r7?.items.map(\.identity) == [1])
    }
}
