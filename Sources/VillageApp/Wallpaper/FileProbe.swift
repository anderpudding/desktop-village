import Foundation

/// Finds out whether the user's pictures are still there, without ever making the app wait: on a network drive that
/// has gone away, looking at a file can take minutes.
@MainActor
final class FileProbe {
    /// A file that was considered missing is available again, with or without a prior timeout.
    var onRecovery: (() -> Void)?

    private let patience: TimeInterval
    private let look: @Sendable (URL) -> Bool
    private var answers: [URL: Bool] = [:]
    /// Being looked at. One look at a time for each, however often it is asked for.
    private var running: Set<URL> = []
    /// Of those, the ones that took too long. Until they answer they count as gone.
    private var overdue: Set<URL> = []
    private var waiting: [(left: Set<URL>, done: CheckedContinuation<Void, Never>, id: UUID)] = []

    init(patience: TimeInterval = 3, look: @escaping @Sendable (URL) -> Bool = FileProbe.isFile) {
        self.patience = patience
        self.look = look
    }

    /// What the last look said. False as long as there was none.
    func exists(_ url: URL) -> Bool { answers[url] ?? false }

    func knows(_ urls: Set<URL>) -> Bool { urls.allSatisfy { answers[$0] != nil } }

    /// A timeout is not a missing file: its lookup is still running.
    func isPending(_ url: URL) -> Bool { running.contains(url) }

    /// Looks again. Returns when all have answered, or have had the time to.
    func refresh(_ urls: Set<URL>) async {
        for url in urls.subtracting(running) { start(url) }
        let left = urls.intersection(running).subtracting(overdue)
        guard !left.isEmpty else { return }
        let id = UUID()
        await withCheckedContinuation { done in
            waiting.append((left, done, id))
            DispatchQueue.main.asyncAfter(deadline: .now() + patience) { [weak self] in
                MainActor.assumeIsolated { self?.giveUp(id) }
            }
        }
    }

    private func start(_ url: URL) {
        running.insert(url)
        let look = look
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let there = look(url)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.finish(url, there) }
            }
        }
    }

    private func finish(_ url: URL, _ there: Bool) {
        running.remove(url)
        let recovered = answers[url] == false && there
        answers[url] = there
        overdue.remove(url)
        if recovered { onRecovery?() }
        for i in waiting.indices { waiting[i].left.remove(url) }
        let ready = waiting.filter(\.left.isEmpty)
        waiting.removeAll(where: \.left.isEmpty)
        ready.forEach { $0.done.resume() }
    }

    private func giveUp(_ id: UUID) {
        guard let i = waiting.firstIndex(where: { $0.id == id }) else { return }
        let late = waiting.remove(at: i)
        for url in late.left {
            overdue.insert(url)
            answers[url] = false
        }
        late.done.resume()
    }

    @Sendable nonisolated static func isFile(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && !isDirectory.boolValue
    }
}
