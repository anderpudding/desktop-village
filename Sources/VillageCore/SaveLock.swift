import Darwin
import Foundation

/// Only one running copy may use a save folder: two would overwrite each other's save. The lock belongs to the
/// folder, so a development run that keeps its save somewhere else is in nobody's way. macOS lets go of it when the
/// copy that holds it ends, however it ends.
public final class SaveLock: @unchecked Sendable {
    public enum Outcome: Sendable {
        /// Keep it for as long as the app runs.
        case mine(SaveLock)
        /// Another copy uses the folder.
        case taken
        /// The folder cannot be locked, which says nothing about other copies.
        case unavailable
    }

    public static let fileName = ".lock"

    private let descriptor: Int32

    private init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    deinit { close(descriptor) }

    public static func take(in directory: URL) -> Outcome {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent(fileName).path
        let descriptor = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard descriptor >= 0 else { return .unavailable }
        if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { return .mine(SaveLock(descriptor: descriptor)) }
        let error = errno
        close(descriptor)
        return error == EWOULDBLOCK ? .taken : .unavailable
    }
}
