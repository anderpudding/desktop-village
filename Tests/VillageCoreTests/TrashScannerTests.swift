import Testing
import Foundation
@testable import VillageCore

@Suite struct TrashScannerTests {
    func makeDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    @Test func nameFlagsNFD() {
        let f = NameAnalyzer.flags(for: "보고서_최종_최종.pdf".decomposedStringWithCanonicalMapping)
        #expect(f.finalCount == 2)
    }

    @Test func nameFlagsMisc() {
        #expect(NameAnalyzer.flags(for: "스크린샷 2026-12-09.png").isScreenshot)
        let u = NameAnalyzer.flags(for: "Untitled 3.txt")
        #expect(u.isUntitled && u.hasCopyMarker)
        let p = NameAnalyzer.flags(for: "🎉파티.mov")
        #expect(p == NameFlags(finalCount: 0, isScreenshot: false, isUntitled: false, hasCopyMarker: false))
    }

    @Test func ignoresDSStore() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        FileManager.default.createFile(atPath: d.appendingPathComponent(".DS_Store").path, contents: Data())
        FileManager.default.createFile(atPath: d.appendingPathComponent("a.png").path, contents: Data())
        #expect(try TrashScanner.entries(in: d) == ["a.png"])
    }

    @Test func newEntriesDiff() {
        #expect(TrashScanner.newEntries(previous: ["a"], current: ["a", "b", "파일 2.png"]) == ["b", "파일 2.png"])
    }

    @Test func readsFileMetadata() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let u = d.appendingPathComponent("x.PNG")
        try Data([1, 2, 3]).write(to: u)
        let items = TrashScanner.readItems(at: u)
        #expect(items.count == 1)
        #expect(items[0].category == .art)
        #expect(items[0].ext == "png")
        #expect(items[0].sizeBytes == 3)
        #expect(items[0].isDirectory == false)
    }

    @Test func folderIsExpandedAndCapped() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let folder = d.appendingPathComponent("big")
        let sub = folder.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        for i in 0..<600 {
            let base = i % 2 == 0 ? folder : sub
            try Data([0]).write(to: base.appendingPathComponent("f\(i).txt"))
        }
        #expect(TrashScanner.readItems(at: folder).count == 500)
    }

    @Test func emptyFolderYieldsNothing() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        #expect(TrashScanner.readItems(at: d).isEmpty)
    }

    @Test func vanishedFileYieldsNothing() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        #expect(TrashScanner.readItems(at: d.appendingPathComponent("gone.txt")).isEmpty)
        #expect(TrashScanner.readItems(at: d.appendingPathComponent("gone-folder")).isEmpty)
    }

    @Test func zeroByteFileIsStillAnItem() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let u = d.appendingPathComponent("empty.txt")
        try Data().write(to: u)
        let items = TrashScanner.readItems(at: u)
        #expect(items.count == 1)
        #expect(items.first?.sizeBytes == 0)
    }

    @Test func unlistableFolderIsOneItem() throws {
        let d = try makeDir()
        let folder = d.appendingPathComponent("sealed", isDirectory: true)
        defer {
            chmod(folder.path, 0o700)
            try? FileManager.default.removeItem(at: d)
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data([1]).write(to: folder.appendingPathComponent("a.png"))
        chmod(folder.path, 0)
        let items = TrashScanner.readItems(at: folder)
        #expect(items.count == 1)
        #expect(items.first?.isDirectory == true)
        #expect(items.first?.sizeBytes == 0)
        #expect(items.first?.category == .mystic)
    }

    @Test func packageIsSingleItem() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let app = d.appendingPathComponent("Foo.app")
        let macos = app.appendingPathComponent("Contents/MacOS")
        try FileManager.default.createDirectory(at: macos, withIntermediateDirectories: true)
        try Data([0]).write(to: macos.appendingPathComponent("x"))
        let items = TrashScanner.readItems(at: app)
        #expect(items.count == 1)
        #expect(items[0].category == .trade)
    }

    @Test func packageSizeIsSummed() throws {
        let d = try makeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let app = d.appendingPathComponent("Foo.app")
        let macos = app.appendingPathComponent("Contents/MacOS")
        try FileManager.default.createDirectory(at: macos, withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: macos.appendingPathComponent("x"))
        try Data([1, 2, 3, 4, 5]).write(to: app.appendingPathComponent("Contents/y"))
        let items = TrashScanner.readItems(at: app)
        #expect(items.count == 1)
        #expect(items[0].sizeBytes == 8)
    }

    @Test func copyMarkerFinderStyleAndBoundaries() {
        #expect(NameAnalyzer.flags(for: "파일 2.png").hasCopyMarker)
        #expect(!NameAnalyzer.flags(for: "a 1.png").hasCopyMarker)
        #expect(NameAnalyzer.flags(for: "a 2.png").hasCopyMarker)
        #expect(NameAnalyzer.flags(for: "a 99.png").hasCopyMarker)
        #expect(!NameAnalyzer.flags(for: "a 100.png").hasCopyMarker)
    }
}
