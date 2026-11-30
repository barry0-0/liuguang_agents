import Foundation
import Testing

@testable import Liuguang

struct PiSessionCurrentModelTests {
    @Test func findsTheModelChosenAtTheStartOfALongSession() throws {
        let file = try makeTemporaryDirectory().appendingPathComponent("session.jsonl")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let lines = """
        {"type":"model_change","id":"a","timestamp":"2026-11-30T02:03:46.989Z","modelId":"workbuddy-ai/hy4flash-free"}
        """ + String(repeating: "\n{\"type\":\"note\",\"text\":\"filler\"}", count: 30_000)
        try (lines + "\n").write(to: file, atomically: true, encoding: .utf8)

        #expect(PiSessionCurrentModel.latest(in: file) == "workbuddy-ai/hy4flash-free")
    }

    @Test func theNewerOfAHeadAndTailChangeWins() throws {
        let file = try makeTemporaryDirectory().appendingPathComponent("session.jsonl")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let lines = """
        {"type":"model_change","id":"a","timestamp":"2026-11-30T02:00:00.000Z","modelId":"old-model"}
        """ + String(repeating: "\n{\"type\":\"note\",\"text\":\"filler\"}", count: 30_000)
            + "\n{\"type\":\"model_change\",\"id\":\"b\",\"timestamp\":\"2026-11-30T03:00:00.000Z\",\"modelId\":\"new-model\"}"
        try (lines + "\n").write(to: file, atomically: true, encoding: .utf8)

        #expect(PiSessionCurrentModel.latest(in: file) == "new-model")
    }
}
