import AppKit
import SwiftUI

/// The images the prompt line really refers to, either by a marker the CLI types or by a pasted image path. The
/// token is taken from the prompt text, so the strip can only show what the input actually holds.
@MainActor
final class TerminalImageAttachments: ObservableObject {
    struct Attachment: Identifiable, Equatable {
        let id = UUID()
        let image: NSImage
        /// The exact text in the prompt that refers to this image: `[Image #2]` or a file path.
        let token: String

        var label: String { token }
    }

    @Published private(set) var items: [Attachment] = []

    /// Rebuilds the strip from the prompt's current tokens. A token that survives keeps its attachment, including
    /// its image and identity; only a new token asks for an image.
    func synchronize(with tokens: [TerminalPromptImageToken], imageFor: (TerminalPromptImageToken) -> NSImage?) {
        var surviving = items
        var next: [Attachment] = []
        for token in tokens {
            if let index = surviving.firstIndex(where: { $0.token == token.text }) {
                next.append(surviving.remove(at: index))
            } else if let image = imageFor(token) {
                next.append(Attachment(image: image, token: token.text))
            }
        }
        guard next != items else { return }
        items = next
    }

    func clear() {
        items.removeAll()
    }
}
