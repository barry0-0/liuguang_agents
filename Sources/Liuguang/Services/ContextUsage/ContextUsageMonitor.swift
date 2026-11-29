import Foundation

/// A CLI tab's context status: how much of its window the session fills, and the model the session's file names.
struct ContextUsageStatus: Equatable, Sendable {
    let usage: ContextUsage?
    let modelID: String?
}

/// Reads a session's context status off the main actor: a session file's tail reaches a megabyte, and a SQLite
/// source can wait on its lock for up to a second.
private actor ContextStatusReader {
    func read(conversation: Conversation?) -> ContextUsageStatus {
        ContextUsageStatus(
            usage: ContextUsageReader.read(conversation: conversation),
            modelID: conversation.flatMap { CLIControlCatalog.currentModelID(for: $0) }
        )
    }
}

/// Keeps one terminal tab's context status current, by reading the session's file again after a while.
///
/// The conversation is taken anew at every tick, so a tab whose CLI moved to another session, as after Claude's
/// `/clear` or Codex's `/resume`, is followed without the view recreating the monitor.
@MainActor
final class ContextUsageMonitor {
    private let conversation: () -> Conversation?
    private var task: Task<Void, Never>?
    private let onChange: @MainActor (ContextUsageStatus) -> Void
    private var newestRead = 0
    private var lastStatus: ContextUsageStatus?
    private let reader = ContextStatusReader()

    init(conversation: @escaping () -> Conversation?, onChange: @MainActor @escaping (ContextUsageStatus) -> Void) {
        self.conversation = conversation
        self.onChange = onChange
    }

    func start() {
        guard task == nil else { return }
        refresh()
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard let self, !Task.isCancelled else { return }
                self.refresh()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func refresh() {
        let conversation = self.conversation()
        newestRead += 1
        let generation = newestRead
        Task { [weak self, reader] in
            let status = await reader.read(conversation: conversation)
            self?.emit(status, from: generation)
        }
    }

    private func emit(_ status: ContextUsageStatus, from generation: Int) {
        guard generation == newestRead, lastStatus != status else { return }
        lastStatus = status
        onChange(status)
    }

    private static let pollInterval = Duration.seconds(2)
}
