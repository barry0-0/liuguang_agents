import AppKit

@MainActor
protocol TabTerminalView: NSView, TerminalTextFinding {
    var onFocus: (() -> Void)? { get set }
    var onBackgroundColorChange: (() -> Void)? { get set }
    var onUnheardLightDarkChange: (() -> Void)? { get set }
    var reportsThemeAfterNextBackgroundQuery: Bool { get }
    func reportThemeAfterNextBackgroundQuery()
    func cancelThemeReportAfterNextBackgroundQuery()
    var makeContextMenu: ((_ linkUnderPointer: String?) -> NSMenu)? { get set }
    var onOpenLink: ((String) -> Void)? { get set }
    var onReturnKeyPressed: (() -> Void)? { get set }
    var onImageMarkerClicked: ((String) -> Void)? { get set }
    func currentPromptText() -> String?
    /// The rows at and below the caret when the CLI's prompt layout cannot be recognised. Pi's clipboard-image paste
    /// puts a path here even when its prompt rules are off-screen.
    func visiblePromptFallbackText() -> String?
    func imageMarker(under event: NSEvent) -> String?
    func link(under event: NSEvent) -> String?
    var selectionActive: Bool { get }
    var promptSelection: TerminalPromptSelection { get }
    func copy(_ sender: Any)
    func paste(_ sender: Any)
    var marginColor: NSColor { get }
    var trailingMarginWidth: CGFloat { get }
    var cliRunsInTmux: Bool { get set }
    var isOnAlternateScreen: Bool { get }
    var acceptsDroppedFiles: Bool { get set }
    var copyDroppedFilesToHost: ((_ fileURLs: [URL]) -> Bool)? { get set }
    var imagePaste: TerminalImagePaste { get }
    @discardableResult
    func typeDroppedPaths(_ paths: [String]) -> Bool
    func sendText(_ text: String)
    func setWorkspaceActive(_ isActive: Bool)
    func startProcess(executable: String, args: [String], environment: [String]?, execName: String?, currentDirectory: String?)
    var processID: Int32 { get }
    func terminate()
    func connectProcessObserver(_ observer: TerminalProcessObserver)
}

extension SelectableTerminalView: TabTerminalView {
    var marginColor: NSColor { nativeBackgroundColor }
    /// None: SwiftTerm keeps its scroller's width free inside its own view.
    var trailingMarginWidth: CGFloat { 0 }
    var processID: Int32 { process.shellPid }
    var isOnAlternateScreen: Bool { terminal.isCurrentBufferAlternate }

    func sendText(_ text: String) { send(txt: text) }

    func currentPromptText() -> String? {
        guard let screen = screenForPromptSelection() else { return nil }
        return promptSelection.layout?.prompt(on: screen)?.text
    }

    func visiblePromptFallbackText() -> String? {
        guard let screen = screenForPromptSelection(), screen.rows.indices.contains(screen.cursor.row) else { return nil }
        let caret = screen.cursor.row
        // A prompt the rules cannot place still has its earlier rows on screen. Walk up to the rule above it, so a
        // pasted image path on a previous line is not lost when the user breaks the input into several lines.
        var first = caret
        while first > 0, caret - first < 8 {
            if isPromptRule(screen.rows[first - 1], columnCount: screen.columnCount) { break }
            first -= 1
        }
        first = max(first, caret - 8)
        let last = min(screen.rows.count - 1, caret + 2)
        let text = (first...last)
            .compactMap { row -> String? in
                guard screen.rows.indices.contains(row) else { return nil }
                let value = screen.rows[row].text(fromColumn: 0).text.trimmingCharacters(in: .whitespaces)
                return value.isEmpty ? nil : value
            }
            .joined(separator: "\n")
        return text.isEmpty ? nil : text
    }

    private func isPromptRule(_ row: TerminalScreenRow, columnCount: Int) -> Bool {
        guard let first = row.firstTextIndex, let last = row.lastTextIndex else { return false }
        return row.characters[first...last].allSatisfy { $0 == "─" } && last - first + 1 >= columnCount / 2
    }

    func imageMarker(under event: NSEvent) -> String? {
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point) else { return nil }
        guard let screen = screenForPromptSelection() else { return nil }
        for row in screen.rows.indices {
            let lineText = String(screen.rows[row].characters)
            guard let range = lineText.range(of: #"\[Image #\d+\]"#, options: .regularExpression) else { continue }
            let start = lineText.distance(from: lineText.startIndex, to: range.lowerBound)
            let end = lineText.distance(from: lineText.startIndex, to: range.upperBound)
            guard let frame = frame(ofCells: start..<end, inRow: row), frame.contains(point) else { continue }
            return String(lineText[range])
        }
        return nil
    }

    func connectProcessObserver(_ observer: TerminalProcessObserver) {
        processDelegate = observer
    }
}

extension TerminalEngine {
    @MainActor
    func makeTabTerminalView(frame: NSRect) -> any TabTerminalView {
        switch self {
        case .swiftTerm: SelectableTerminalView(frame: frame)
        }
    }
}
