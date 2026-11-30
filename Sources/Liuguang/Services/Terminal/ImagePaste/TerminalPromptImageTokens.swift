import AppKit
import Foundation

/// An image reference that is really present in the prompt the CLI is editing. A marker is what Claude Code types
/// after an empty image paste; a path is what a CLI such as Pi leaves when an image file is pasted as text.
enum TerminalPromptImageToken: Equatable {
    case marker(String)
    case path(String)

    var text: String {
        switch self {
        case .marker(let text), .path(let text): return text
        }
    }

    var isMarker: Bool { if case .marker = self { return true } else { return false } }
    var isPath: Bool { if case .path = self { return true } else { return false } }

    /// The local file a path token points at. Escapes from a shell-style paste and a leading `~` are resolved; a path
    /// that cannot be read is not an attachment, since no thumbnail could come from it.
    var fileURL: URL? {
        guard case .path(let text) = self else { return nil }
        let unescaped = text.replacingOccurrences(of: #"\\(.)"#, with: "$1", options: .regularExpression)
        let url = URL(fileURLWithPath: (unescaped as NSString).expandingTildeInPath)
        guard (try? url.checkResourceIsReachable()) == true else { return nil }
        return url
    }
}

/// Reads image references from the prompt text itself, so the strip and the input can never disagree about what is
/// attached. Both forms are matched in document order.
enum TerminalPromptImageTokens {
    private static let markerExpression = try? NSRegularExpression(pattern: #"\[Image #\d+\]"#)
    private static let pathExpression = try? NSRegularExpression(
        pattern: #"(?:/|~/)(?:\\.|[^\\[:space:]])+\.(?:png|jpe?g|gif|tiff?|bmp|heic|heif)(?=[[:space:]]|$)"#,
        options: [.caseInsensitive]
    )

    static func tokens(in promptText: String) -> [TerminalPromptImageToken] {
        let fullRange = NSRange(promptText.startIndex..., in: promptText)
        var matches: [(range: NSRange, token: TerminalPromptImageToken)] = []
        if let markerExpression {
            for match in markerExpression.matches(in: promptText, range: fullRange) {
                guard let range = Range(match.range, in: promptText) else { continue }
                matches.append((match.range, .marker(String(promptText[range]))))
            }
        }
        if let pathExpression {
            for match in pathExpression.matches(in: promptText, range: fullRange) {
                guard let range = Range(match.range, in: promptText) else { continue }
                matches.append((match.range, .path(String(promptText[range]))))
            }
        }
        return matches
            .sorted { $0.range.location < $1.range.location }
            .compactMap { $0.token }
    }
}
