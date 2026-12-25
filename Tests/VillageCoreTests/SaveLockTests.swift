import Foundation
import Testing
@testable import VillageCore

struct SaveLockTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SaveLockTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func oneCopyPerFolder() throws {
        let dir = try folder(); defer { try? FileManager.default.removeItem(at: dir) }
        guard case .mine(let first) = SaveLock.take(in: dir) else { Issue.record("not taken"); return }
        guard case .taken = SaveLock.take(in: dir) else { Issue.record("taken twice"); return }
        withExtendedLifetime(first) {}
    }

    @Test func aCopyThatEndsLetsGo() throws {
        let dir = try folder(); defer { try? FileManager.default.removeItem(at: dir) }
        var first: SaveLock? = { if case .mine(let lock) = SaveLock.take(in: dir) { lock } else { nil } }()
        #expect(first != nil)
        first = nil
        guard case .mine = SaveLock.take(in: dir) else { Issue.record("still held"); return }
    }

    /// A development run with its own save, next to the copy the user has.
    @Test func anotherFolderIsInNobodysWay() throws {
        let a = try folder(), b = try folder()
        defer { [a, b].forEach { try? FileManager.default.removeItem(at: $0) } }
        guard case .mine(let first) = SaveLock.take(in: a), case .mine(let second) = SaveLock.take(in: b) else {
            Issue.record("one folder kept the other from being locked"); return
        }
        withExtendedLifetime((first, second)) {}
    }

    @Test func aFolderThatDoesNotExistYetIsMade() throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let dir = parent.appendingPathComponent("DesktopVillage")
        guard case .mine = SaveLock.take(in: dir) else { Issue.record("not taken"); return }
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent(SaveLock.fileName).path))
    }

    @Test func aFolderThatCannotBeWrittenIsUnavailable() throws {
        let dir = try folder()
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: dir)
        }
        guard case .unavailable = SaveLock.take(in: dir) else { Issue.record("expected unavailable"); return }
    }

    @Test func onlyALiveRegistrationIdentifiesALockedCopy() throws {
        let dir = try folder(); defer { try? FileManager.default.removeItem(at: dir) }
        #expect(!SaveLock.processLocksItsSave(10, in: dir))
        var registration = SaveLock.registerProcess(10, in: dir)
        #expect(registration != nil)
        #expect(SaveLock.processLocksItsSave(10, in: dir))
        #expect(SaveLock.processLocksItsSave(10, in: dir))   // probing must not release the held lock
        #expect(!SaveLock.processLocksItsSave(20, in: dir))
        registration = nil
        #expect(!SaveLock.processLocksItsSave(10, in: dir))   // stale file or a reused PID is not proof
        registration = SaveLock.registerProcess(10, in: dir)
        #expect(registration != nil)
        #expect(SaveLock.processLocksItsSave(10, in: dir))
        withExtendedLifetime(registration) {}
    }

    @Test func aRegistrationThatCannotBeCreatedIsNotTrusted() throws {
        let dir = try folder(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path) }
        #expect(SaveLock.registerProcess(10, in: dir) == nil)
        #expect(!SaveLock.processLocksItsSave(10, in: dir))
    }
}
