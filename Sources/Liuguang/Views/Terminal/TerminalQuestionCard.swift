import SwiftUI

/// A card over the terminal's top trailing corner while its CLI waits for you: it names what the CLI waits on and,
/// for a Claude Code question, offers its options as buttons that answer by typing the selection keys, so the
/// keyboard stays in the terminal.
struct TerminalQuestionCard: View {
    @ObservedObject var session: TerminalSession

    @State private var question: PendingQuestion?
    @State private var monitor: PendingQuestionMonitor?
    @State private var isDismissed = false

    private var isWaiting: Bool {
        if case .needsInput = session.cliActivity { return true }
        return false
    }

    var body: some View {
        Group {
            if isWaiting, !isDismissed {
                card
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onAppear { startMonitor() }
        .onDisappear { monitor?.stop() }
        .onChange(of: question?.toolUseID) {
            isDismissed = false
        }
        .onChange(of: isWaiting) {
            if !isWaiting { isDismissed = false }
        }
    }

    private func startMonitor() {
        guard monitor == nil else { return }
        let terminalSession = session
        monitor = PendingQuestionMonitor(conversation: { terminalSession.conversation }) {
            question = $0
        }
        monitor?.start()
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(ThemePalette.warningText)
                Text(question?.question != nil ? "CLI 提问" : "CLI 等待输入")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(ThemePalette.secondaryText)
                Spacer(minLength: 6)
                Button {
                    isDismissed = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9))
                }
                .buttonStyle(.plain)
                .foregroundStyle(ThemePalette.tertiaryText)
                .help("暂时收起，等待状态变化时再显示")
            }
            if let question {
                if let text = question.question {
                    Text(text)
                        .font(.system(size: 10))
                        .foregroundStyle(ThemePalette.secondaryText)
                        .lineLimit(3)
                }
                if question.supportsClickToAnswer {
                    ForEach(Array(question.options.prefix(4).enumerated()), id: \.offset) { index, label in
                        Button {
                            answer(optionIndex: index)
                        } label: {
                            Text(label)
                                .font(.system(size: 10))
                                .foregroundStyle(ThemePalette.secondaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(ThemePalette.contentSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .help("发送 \(index) 次方向键并回车选择")
                    }
                } else if question.question == nil {
                    Text("正在等待 \(question.toolName) 的处理结果，请在终端中操作。")
                        .font(.system(size: 10))
                        .foregroundStyle(ThemePalette.tertiaryText)
                }
            }
            Button {
                focusTerminal()
            } label: {
                Label("在终端中作答", systemImage: "keyboard")
                    .font(.system(size: 10))
                    .foregroundStyle(ThemePalette.secondaryText)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .frame(width: 240)
        .background(ThemePalette.raisedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ThemePalette.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.14), radius: 8, y: 2)
        .padding([.top, .trailing], 4)
    }

    private func answer(optionIndex: Int) {
        focusTerminal()
        // A fresh question highlights its first option, so the button sends that many Down arrows and a Return.
        let selection = String(repeating: "\u{1B}[B", count: optionIndex)
        session.terminalView.sendText(selection + "\r")
    }

    private func focusTerminal() {
        session.terminalView.window?.makeFirstResponder(session.terminalView)
    }
}
