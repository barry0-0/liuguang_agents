import Foundation

/// The CLI's newest unanswered tool call, read from the session file's tail: the call a CLI waits on has no result
/// yet. Claude Code's AskUserQuestion carries the question and its option labels, which the tab's waiting card can
/// answer by typing the arrow keys that select the option.
struct PendingQuestion: Equatable, Sendable {
    let toolUseID: String
    let toolName: String
    let question: String?
    let options: [String]
    /// AskUserQuestion with several questions needs the CLI's own UI to walk through them, so only its first
    /// question offers click-to-answer buttons and only when it stands alone.
    let supportsClickToAnswer: Bool

    static func == (first: PendingQuestion, second: PendingQuestion) -> Bool {
        first.toolUseID == second.toolUseID
    }
}

extension PendingQuestion {
    static func parse(lines: [Data]) -> PendingQuestion? {
        var answeredIDs = Set<String>()
        var records: [[String: Any]] = []
        for line in lines {
            guard let record = ConversationMetadata.object(from: line), record["isSidechain"] as? Bool != true else { continue }
            records.append(record)
        }
        for record in records where record["type"] as? String == "user" {
            let content = (record["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            for part in content where (part["type"] as? String) == "tool_result" {
                if let id = part["tool_use_id"] as? String { answeredIDs.insert(id) }
            }
        }
        for record in records.reversed() {
            guard record["type"] as? String == "assistant",
                let message = record["message"] as? [String: Any]
            else { continue }
            for part in (message["content"] as? [[String: Any]] ?? []).reversed() {
                guard (part["type"] as? String) == "tool_use", let id = part["id"] as? String, !answeredIDs.contains(id),
                    let name = part["name"] as? String, !name.isEmpty
                else { continue }
                let input = part["input"] as? [String: Any] ?? [:]
                return pending(toolName: name, input: input, toolUseID: id)
            }
        }
        return nil
    }

    private static func pending(toolName: String, input: [String: Any], toolUseID: String) -> PendingQuestion {
        guard toolName == "AskUserQuestion", let questions = input["questions"] as? [[String: Any]],
            let first = questions.first
        else {
            return PendingQuestion(toolUseID: toolUseID, toolName: toolName, question: nil, options: [], supportsClickToAnswer: false)
        }
        let question = first["question"] as? String
        let options = (first["options"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
        return PendingQuestion(
            toolUseID: toolUseID, toolName: toolName, question: question, options: options,
            supportsClickToAnswer: questions.count == 1 && !options.isEmpty
        )
    }
}
