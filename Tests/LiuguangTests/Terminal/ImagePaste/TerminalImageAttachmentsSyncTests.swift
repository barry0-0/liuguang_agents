import AppKit
import Testing

@testable import Liuguang

@MainActor
struct TerminalImageAttachmentsSyncTests {
    private let image = NSImage(data: makePNGData())!

    @Test func tokensSurviveWithTheirImageAndIdentity() {
        let attachments = TerminalImageAttachments()
        let token = TerminalPromptImageToken.marker("[Image #2]")
        attachments.synchronize(with: [token]) { _ in image }
        let first = attachments.items.first

        attachments.synchronize(with: [token]) { _ in nil }

        #expect(attachments.items.count == 1)
        #expect(attachments.items.first == first)
        #expect(attachments.items.first?.label == "[Image #2]")
    }

    @Test func tokensThePromptDroppedDisappear() {
        let attachments = TerminalImageAttachments()
        attachments.synchronize(with: [.path("/tmp/a.png")]) { _ in image }

        attachments.synchronize(with: []) { _ in image }

        #expect(attachments.items.isEmpty)
    }
}
