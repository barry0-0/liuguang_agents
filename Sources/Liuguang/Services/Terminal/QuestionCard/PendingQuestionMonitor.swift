import Foundation

/// Reads a session's newest unanswered tool call off the main actor: the transcript tail is read and parsed away
/// from the interface, like the context usage is.
private actor PendingQuestionReader {
    func read(conversation: Conversation?) -> PendingQuestion? {
        guard let conversation else { return nil }
        return PendingQuestion.parse(lines: JSONLinesReader.trailingLines(in: conversation.sourceFile, maximumByteCount: 256_000))
    }
}

/// Keeps one terminal tab's pending question current, by reading the session's file again after a while. The
/// conversation is taken anew at every tick, so a tab that its CLI moved to another session is followed without
/// the view recreating the monitor.
@MainActor
final class PendingQuestionMonitor {
    private let conversation: () -> Conversation?
    private var task: Task<Void, Never>?
    private let onChange: @MainActor (PendingQuestion?) -> Void
    private var lastQuestion: PendingQuestion?
    private let reader = PendingQuestionReader()

    init(conversation: @escaping () -> Conversation?, onChange: @MainActor @escaping (PendingQuestion?) -> Void) {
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
        Task { [weak self, reader] in
            let question = await reader.read(conversation: conversation)
            self?.emit(question)
        }
    }

    private func emit(_ question: PendingQuestion?) {
        guard question != lastQuestion else { return }
        lastQuestion = question
        onChange(question)
    }

    private static let pollInterval = Duration.seconds(2)
}
