import Foundation
import Testing
@testable import VillageCore

@Suite struct UpdateFeedTests {
    private static let feed = "https://example.com/appcast.xml"
    /// 32 bytes, like a real one.
    private static let key = Data(repeating: 7, count: 32).base64EncodedString()

    @Test func aFeedAndAKeySwitchUpdatesOn() {
        #expect(UpdateFeed(feed: Self.feed, key: Self.key)?.url.absoluteString == Self.feed)
        #expect(UpdateFeed(feed: "HTTPS://example.com/a.xml", key: Self.key) != nil)
    }

    @Test(arguments: [
        nil, "", " ", "$(DV_FEED_URL)", "example.com/appcast.xml", "https://", "https:///appcast.xml", "https",
        "http://example.com/appcast.xml", "file:///appcast.xml", "ftp://example.com/appcast.xml", " https://example.com/a.xml",
    ] as [String?])
    func withoutAProperFeedTheyAreOff(feed: String?) {
        #expect(UpdateFeed(feed: feed, key: Self.key) == nil)
    }

    @Test(arguments: [
        nil, "", "$(DV_SPARKLE_KEY)", "not base64!", "c2hvcnQ=", Data(repeating: 7, count: 33).base64EncodedString(),
    ] as [String?])
    func withoutAProperKeyTheyAreOff(key: String?) {
        #expect(UpdateFeed(feed: Self.feed, key: key) == nil)
    }
}
