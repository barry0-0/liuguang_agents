import Foundation
import Testing

@testable import Liuguang

struct TerminalPromptImageTokensTests {
    @Test func markerAndPathTokensAreDistinguished() {
        #expect(TerminalPromptImageToken.marker("[Image #1]").isMarker)
        #expect(!TerminalPromptImageToken.marker("[Image #1]").isPath)
        #expect(TerminalPromptImageToken.path("/tmp/a.png").isPath)
        #expect(!TerminalPromptImageToken.path("/tmp/a.png").isMarker)
    }

    @Test func readsMarkersTheCliTypes() {
        #expect(TerminalPromptImageTokens.tokens(in: "look [Image #2] here") == [.marker("[Image #2]")])
        #expect(TerminalPromptImageTokens.tokens(in: "[Image #1] [Image #10]").count == 2)
        #expect(TerminalPromptImageTokens.tokens(in: "no image here").isEmpty)
    }

    @Test func readsOnlyReadableImagePaths() throws {
        let folder = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let shot = folder.appendingPathComponent("shot.png")
        try makePNGData().write(to: shot)
        let missing = folder.appendingPathComponent("gone.jpg").path

        #expect(TerminalPromptImageTokens.tokens(in: "look \(shot.path) here") == [.path(shot.path)])
        // An unreadable path is still a prompt token, but it cannot produce a thumbnail.
        #expect(TerminalPromptImageTokens.tokens(in: missing).first?.fileURL == nil)
        #expect(TerminalPromptImageTokens.tokens(in: "\(shot.path).txt").isEmpty)
    }

    @Test func readsShellEscapedPathsAndKeepsTheirTokenText() throws {
        let folder = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let shot = folder.appendingPathComponent("my shot.png")
        try makePNGData().write(to: shot)
        let pasted = TerminalFileDropPaste.escapedPath(shot.path)

        let tokens = TerminalPromptImageTokens.tokens(in: "see \(pasted) now")
        #expect(tokens == [.path(pasted)])
        #expect(tokens.first?.fileURL == shot)
    }

    @Test func keepsBothKindsInPromptOrder() throws {
        let folder = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let shot = folder.appendingPathComponent("a.png")
        try makePNGData().write(to: shot)

        #expect(
            TerminalPromptImageTokens.tokens(in: "[Image #3] then \(shot.path)") == [
                .marker("[Image #3]"), .path(shot.path),
            ]
        )
    }
}
