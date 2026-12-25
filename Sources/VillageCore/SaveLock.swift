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

    /// A live, process-specific lock distinguishes copies using save locks from older versions.
    /// Keep the registration along with the save lock. A stale file is harmless: only a held lock counts.
    public static func registerProcess() -> SaveLock? {
        registerProcess(ProcessInfo.processInfo.processIdentifier, in: processDirectory)
    }

    public static func processLocksItsSave(_ pid: Int32) -> Bool {
        processLocksItsSave(pid, in: processDirectory)
    }

    private static var processDirectory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("dev.desktopvillage.save-locks", isDirectory: true)
    }

    // The directory is injectable so tests do not announce themselves as the running app.
    static func registerProcess(_ pid: Int32, in directory: URL) -> SaveLock? {
        if case .mine(let registration) = take(in: directory.appendingPathComponent(String(pid))) { return registration }
        return nil
    }

    static func processLocksItsSave(_ pid: Int32, in directory: URL) -> Bool {
        let path = directory.appendingPathComponent(String(pid)).appendingPathComponent(fileName).path
        let descriptor = open(path, O_RDWR | O_CLOEXEC)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { return false }
        return errno == EWOULDBLOCK
    }
}
