import Testing
@testable import VillageCore

@Suite struct CategoryTests {
    @Test func classifiesKnownExtensions() {
        let cases: [(String, Category)] = [
            ("png", .art), ("HEIC", .art), ("psd", .art),
            ("pdf", .history), ("hwp", .history), ("key", .history),
            ("m4a", .music), ("mov", .music),
            ("swift", .tech), ("csv", .tech), ("ipynb", .tech),
            ("dmg", .trade), ("zip", .trade), ("app", .trade),
        ]
        for (ext, expected) in cases {
            #expect(FileClassifier.category(forExtension: ext) == expected, "\(ext)")
        }
    }

    @Test func unknownIsMystic() {
        #expect(FileClassifier.category(forExtension: "xyz") == .mystic)
        #expect(FileClassifier.category(forExtension: "") == .mystic)
    }
}
