import Foundation

public enum CloudFiles {
    /// Runs `body` with downloads of cloud-only files and folders turned off on this thread: listing such a
    /// folder then fails at once instead of waiting for the network.
    public static func withoutDownloading<T>(_ body: () throws -> T) rethrows -> T {
        let type = IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES
        let before = getiopolicy_np(type, IOPOL_SCOPE_THREAD)
        setiopolicy_np(type, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
        defer { setiopolicy_np(type, IOPOL_SCOPE_THREAD, before >= 0 ? before : IOPOL_MATERIALIZE_DATALESS_FILES_DEFAULT) }
        return try body()
    }
}
