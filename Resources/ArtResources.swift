import Foundation

/// The same resource bundle is used by `swift run`, tests and the packaged app.
public enum ArtResources {
    public static var rootURL: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Art", isDirectory: true)
    }

    /// Other people's work, each with its own license next to it.
    public static var fontsURL: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Fonts", isDirectory: true)
    }
}
