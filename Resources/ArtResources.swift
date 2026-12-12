import Foundation

/// The same resource bundle is used by `swift run`, tests and the packaged app.
public enum ArtResources {
    public static var rootURL: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Art", isDirectory: true)
    }
}
