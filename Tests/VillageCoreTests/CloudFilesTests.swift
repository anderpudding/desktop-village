import Testing
import Foundation
@testable import VillageCore

/// No test can make a real cloud-only file, so these check the switch itself.
@Suite struct CloudFilesTests {
    private let type = IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES
    private var policy: Int32 { getiopolicy_np(type, IOPOL_SCOPE_THREAD) }
    private struct Oops: Error {}

    private func with(_ policy: Int32, _ body: () throws -> Void) rethrows {
        setiopolicy_np(type, IOPOL_SCOPE_THREAD, policy)
        defer { setiopolicy_np(type, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_DEFAULT) }
        try body()
    }

    @Test(arguments: [IOPOL_MATERIALIZE_DATALESS_FILES_DEFAULT, IOPOL_MATERIALIZE_DATALESS_FILES_OFF, IOPOL_MATERIALIZE_DATALESS_FILES_ON])
    func nothingIsDownloadedInsideAndThePolicyComesBack(_ before: Int32) {
        with(before) {
            let inside = CloudFiles.withoutDownloading { policy }
            #expect(inside == IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
            #expect(policy == before)
            #expect(throws: Oops.self) { try CloudFiles.withoutDownloading { throw Oops() } }
            #expect(policy == before)
            CloudFiles.withoutDownloading {
                CloudFiles.withoutDownloading {}
                #expect(policy == IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
            }
            #expect(policy == before)
        }
    }

    @Test func scansPutThePolicyBack() throws {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: d) }
        with(IOPOL_MATERIALIZE_DATALESS_FILES_ON) {
            _ = TrashScanner.readItems(at: d)
            _ = TrashScanner.readItems(at: d.appendingPathComponent("gone"))
            _ = try? TrashScanner.entries(in: d)
            _ = try? TrashScanner.entries(in: d.appendingPathComponent("gone"))
            var ledger = TrashLedger()
            _ = ledger.look(at: d)
            #expect(policy == IOPOL_MATERIALIZE_DATALESS_FILES_ON)
        }
    }
}
