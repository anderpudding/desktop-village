import Foundation

/// Where new versions of the app are announced. There is none unless the bundle names both a safe address and
/// the key that updates are signed with; then the app must not look for updates at all.
public struct UpdateFeed: Equatable, Sendable {
    public let url: URL

    /// `key`: the public half of the Ed25519 key, in Base64.
    public init?(feed: String?, key: String?) {
        guard let feed, let url = URL(string: feed), url.scheme?.lowercased() == "https", url.host()?.isEmpty == false,
              let key, Data(base64Encoded: key)?.count == 32 else { return nil }
        self.url = url
    }
}
