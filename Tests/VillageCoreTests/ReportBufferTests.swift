import Testing
import Foundation
@testable import VillageCore

private func items(_ n: Int) -> [DeletedItem] {
    Array(repeating: DeletedItem(category: .tech, ext: "x", sizeBytes: 1, isDirectory: false, createdAt: nil, modifiedAt: nil,
                                 nameFlags: NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false),
                                 identity: 1), count: n)
}

@Suite struct ReportBufferTests {
    /// Times are seconds of uptime.
    @Test func theFirstFileGoesAtOnce() {
        var b = ReportBuffer()
        let r = b.add(items(1), at: 100)
        #expect(r.count == 1)
    }

    @Test func quickOnesGoTogether() {
        var b = ReportBuffer()
        _ = b.add(items(1), at: 100)
        for i in 1...5 {
            let r = b.add(items(1), at: 100 + Double(i) * 0.05)
            #expect(r.isEmpty)
        }
        let rest = b.finish(at: 100.26)
        #expect(rest.count == 5)
        let again = b.finish(at: 100.27)
        #expect(again.isEmpty)
    }

    /// Several large app bundles, each slow to size up.
    @Test func slowOnesGoOneByOne() {
        var b = ReportBuffer()
        for i in 0..<4 {
            let r = b.add(items(1), at: 100 + Double(i) * 0.5)
            #expect(r.count == 1)
        }
    }

    @Test func manyGoWithoutWaiting() {
        var b = ReportBuffer()
        _ = b.add(items(1), at: 100)
        let some = b.add(items(150), at: 100.01)
        #expect(some.isEmpty)
        let full = b.add(items(50), at: 100.02)
        #expect(full.count == 200)
    }

    @Test func nothingIsReportedForNothing() {
        var b = ReportBuffer()
        let r = b.add([], at: 100)
        #expect(r.isEmpty)
        let first = b.add(items(1), at: 100.01)
        #expect(first.count == 1)   // an empty report does not count as one
    }
}
