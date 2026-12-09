import Testing
import Foundation
@testable import VillageCore

@Suite struct TrashLedgerTests {
    private func makeDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    private func put(_ name: String, in dir: URL) throws {
        try Data([1]).write(to: dir.appendingPathComponent(name))
    }

    private func names(_ look: TrashLedger.Look) -> [String]? {
        guard case .added(let urls) = look else { return nil }
        return urls.map(\.lastPathComponent)
    }

    @Test func firstLookCountsNothing() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        try put("old.txt", in: d)
        var ledger = TrashLedger()
        #expect(names(ledger.look(at: d)) == [])
        #expect(names(ledger.look(at: d)) == [])
        try put("new.txt", in: d)
        #expect(names(ledger.look(at: d)) == ["new.txt"])
        #expect(names(ledger.look(at: d)) == [])
    }

    @Test func removedAndPutBackIsNewAgain() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        try put("a.txt", in: d)
        var ledger = TrashLedger()
        _ = ledger.look(at: d)
        try FileManager.default.removeItem(at: d.appendingPathComponent("a.txt"))
        #expect(names(ledger.look(at: d)) == [])
        try put("a.txt", in: d)
        #expect(names(ledger.look(at: d)) == ["a.txt"])
    }

    @Test func whatArrivesWhileForgottenIsNeverCounted() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        var ledger = TrashLedger()
        _ = ledger.look(at: d)
        ledger.forget { $0 == d.path }
        try put("meanwhile.txt", in: d)
        #expect(names(ledger.look(at: d)) == [])
        try put("after.txt", in: d)
        #expect(names(ledger.look(at: d)) == ["after.txt"])
    }

    @Test func whatArrivesWhileUnreadableIsNeverCounted() throws {
        let d = try makeDir()
        defer {
            chmod(d.path, 0o700)
            try? FileManager.default.removeItem(at: d)
        }
        var ledger = TrashLedger()
        _ = ledger.look(at: d)
        try put("meanwhile.txt", in: d)
        chmod(d.path, 0o300)
        #expect(ledger.look(at: d) == .unreadable)
        #expect(ledger.look(at: d) == .unreadable)
        chmod(d.path, 0o700)
        #expect(names(ledger.look(at: d)) == [])
        try put("after.txt", in: d)
        #expect(names(ledger.look(at: d)) == ["after.txt"])
    }

    /// An external volume has no trash folder until something on it is thrown away.
    @Test func firstFileInAFolderThatDidNotExistCounts() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let trash = d.appendingPathComponent("501", isDirectory: true)
        var ledger = TrashLedger()
        #expect(names(ledger.look(at: trash)) == [])
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("first.txt", in: trash)
        #expect(names(ledger.look(at: trash)) == ["first.txt"])
    }

    /// An unplugged volume must not look empty: plugging it back in would count everything on it.
    @Test func folderThatDisappearsStartsOver() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let trash = d.appendingPathComponent("501", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("old.txt", in: trash)
        var ledger = TrashLedger()
        _ = ledger.look(at: trash)
        let away = d.appendingPathComponent("away")
        try FileManager.default.moveItem(at: trash, to: away)
        #expect(ledger.look(at: trash) == .unreadable)
        try FileManager.default.moveItem(at: away, to: trash)
        #expect(names(ledger.look(at: trash)) == [])
    }

    @Test func foldersAreIndependent() throws {
        let a = try makeDir(), b = try makeDir()
        defer { for d in [a, b] { try? FileManager.default.removeItem(at: d) } }
        var ledger = TrashLedger()
        _ = ledger.look(at: a)
        try put("x.txt", in: a)
        try put("x.txt", in: b)
        #expect(names(ledger.look(at: b)) == [])
        #expect(names(ledger.look(at: a)) == ["x.txt"])
    }

    /// Gone is not the same as never there, however often we look.
    @Test func folderThatStaysAwayIsNotTakenForEmpty() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let trash = d.appendingPathComponent("501", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("old.txt", in: trash)
        var ledger = TrashLedger()
        _ = ledger.look(at: trash)
        let away = d.appendingPathComponent("away")
        try FileManager.default.moveItem(at: trash, to: away)
        for _ in 0..<3 {
            let look = ledger.look(at: trash)
            #expect(look == .unreadable)
        }
        try FileManager.default.moveItem(at: away, to: trash)
        #expect(names(ledger.look(at: trash)) == [])
        try put("new.txt", in: trash)
        #expect(names(ledger.look(at: trash)) == ["new.txt"])
    }

    /// The folder cannot even be asked about, as on a volume that hiccups.
    @Test func hiccupKeepsTheBaseline() throws {
        let d = try makeDir()
        let volume = d.appendingPathComponent("volume", isDirectory: true)
        let trash = volume.appendingPathComponent("501", isDirectory: true)
        defer {
            chmod(volume.path, 0o700)
            try? FileManager.default.removeItem(at: d)
        }
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("old.txt", in: trash)
        var ledger = TrashLedger()
        _ = ledger.look(at: trash)
        try put("new.txt", in: trash)
        chmod(volume.path, 0)
        for _ in 0..<3 {
            let look = ledger.look(at: trash)
            #expect(look == .unreadable)
        }
        chmod(volume.path, 0o700)
        #expect(names(ledger.look(at: trash)) == ["new.txt"])
    }

    @Test func hiccupOnTheFirstLookIsNotTakenForEmpty() throws {
        let d = try makeDir()
        let volume = d.appendingPathComponent("volume", isDirectory: true)
        let trash = volume.appendingPathComponent("501", isDirectory: true)
        defer {
            chmod(volume.path, 0o700)
            try? FileManager.default.removeItem(at: d)
        }
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("old.txt", in: trash)
        chmod(volume.path, 0)
        var ledger = TrashLedger()
        let look = ledger.look(at: trash)
        #expect(look == .unreadable)
        chmod(volume.path, 0o700)
        #expect(names(ledger.look(at: trash)) == [])
    }

    @Test func folderThatIsNotThereYetCanBeLookedAtAgain() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let trash = d.appendingPathComponent("501", isDirectory: true)
        var ledger = TrashLedger()
        for _ in 0..<3 { #expect(names(ledger.look(at: trash)) == []) }
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try put("first.txt", in: trash)
        #expect(names(ledger.look(at: trash)) == ["first.txt"])
    }

    /// A volume that hiccups and is then unplugged starts over when it comes back.
    @Test func aBaselineKeptThroughAHiccupCanBeForgotten() throws {
        let d = try makeDir()
        let volume = d.appendingPathComponent("volume", isDirectory: true)
        let trash = volume.appendingPathComponent("501", isDirectory: true)
        defer {
            chmod(volume.path, 0o700)
            try? FileManager.default.removeItem(at: d)
        }
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        var ledger = TrashLedger()
        _ = ledger.look(at: trash)
        chmod(volume.path, 0)
        let look = ledger.look(at: trash)
        #expect(look == .unreadable)
        ledger.forget { $0.hasPrefix(volume.path + "/") }
        chmod(volume.path, 0o700)
        try put("elsewhere.txt", in: trash)
        #expect(names(ledger.look(at: trash)) == [])
    }
}
