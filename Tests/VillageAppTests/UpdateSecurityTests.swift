import Foundation
import Testing

/// What the app's Info.plist asks of the updater. Without these keys, Sparkle is less strict.
@Suite struct UpdateSecurityTests {
    private static var info: [String: Any] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try? Data(contentsOf: root.appendingPathComponent("Resources/Info.plist"))
        return data.flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] } ?? [:]
    }

    @Test(arguments: ["SURequireSignedFeed", "SURequireFeedBundleIdentifier", "SUVerifyUpdateBeforeExtraction"])
    func updatesAreCheckedBeforeTheyAreUsed(key: String) {
        #expect(Self.info[key] as? Bool == true)
    }

    /// Updates only ever come as a disk image with the app in it. An installer package could run as root.
    @Test func installerPackagesAreRefused() {
        #expect(Self.info["SUAllowsPackageUpdates"] as? Bool == false)
    }
}
