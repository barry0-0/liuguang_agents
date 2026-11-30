import Charts
import SwiftUI

struct TerminalRuntimeStatusStrip: View {
    @ObservedObject var session: TerminalSession

    @State private var status = ContextUsageStatus(usage: nil, modelID: nil)
    @State private var monitor: ContextUsageMonitor?
    @State private var feedback: String?
    @State private var showsUsageDetails = false

    private var usageSamples: [ContextUsageSample] { monitor?.samples ?? [] }

    private var provider: ConversationProvider? { session.provider }
    private var models: [CLIControlCatalog.ModelOption] { provider.map(CLIControlCatalog.models(for:)) ?? [] }
    private var permissions: [CLIControlCatalog.PermissionOption] { provider.map(CLIControlCatalog.permissions(for:)) ?? [] }
    private var currentModelID: String? {
        status.modelID ?? provider.flatMap(CLIControlCatalog.currentModelID(for:))
    }
    private var currentModelTitle: String {
        guard let currentModelID else { return "默认模型" }
        return models.first { $0.id == currentModelID }?.title ?? currentModelID
    }

    private var permissionText: String {
        guard let provider else { return "本地终端" }
        return provider.defaultPermissionArguments.isEmpty ? "CLI 默认权限" : "全权限"
    }

    private var commandText: String {
        let command = session.command
        return ([command.executablePath] + command.arguments).joined(separator: " ")
    }

    private var usageStyle: AnyShapeStyle? {
        guard let percent = status.usage?.percent else { return nil }
        if percent >= Self.criticalUsagePercent { return AnyShapeStyle(ThemePalette.errorText) }
        if percent >= Self.highUsagePercent { return AnyShapeStyle(ThemePalette.warningText) }
        return nil
    }

    var body: some View {
        HStack(spacing: 8) {
            if let provider {
                Menu {
                    if models.isEmpty {
                        Text("未找到模型列表")
                    } else {
                        ForEach(models) { model in
                            Button(model.title) { selectModel(model.id) }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        provider.iconImage(size: 12)
                        Text(provider.rawValue)
                        Text(currentModelTitle)
                            .foregroundStyle(ThemePalette.secondaryText)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                    }
                }
                .font(.system(size: 10, weight: .medium))
                .help("选择当前 CLI 的模型")
                .id("\(provider.rawValue)-\(currentModelID ?? "")-\(models.count)")
            }

            Menu {
                if permissions.isEmpty {
                    Text("当前 CLI 无可选权限")
                } else {
                    ForEach(permissions) { permission in
                        Button(permission.title) { selectPermission(permission.id) }
                    }
                }
            } label: {
                Label(permissionText, systemImage: "lock.open")
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(ThemePalette.secondaryText)
            .help("选择当前 CLI 的权限模式")

            Button {
                showsUsageDetails = true
            } label: {
                Label(status.usage?.label ?? "上下文 —", systemImage: "chart.bar")
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(usageStyle ?? AnyShapeStyle(ThemePalette.secondaryText))
            .help("查看上下文明细")
            .popover(isPresented: $showsUsageDetails, arrowEdge: .bottom) {
                ContextUsageDetailsCard(status: status, samples: usageSamples, session: session, onRefresh: { refreshUsage() })
                    .padding(12)
                    .frame(width: 260)
            }

            Spacer(minLength: 6)
            if let feedback {
                Text(feedback)
                    .font(.system(size: 9))
                    .foregroundStyle(ThemePalette.tertiaryText)
                    .lineLimit(1)
            }
            Text(commandText)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(ThemePalette.tertiaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(commandText)
        }
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(ThemePalette.raisedSurface)
        .overlay(alignment: .bottom) { ThemeDivider() }
        .onAppear {
            let terminalSession = session
            monitor = ContextUsageMonitor(conversation: { terminalSession.conversation }) { status = $0 }
            monitor?.start()
        }
        .onDisappear { monitor?.stop() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(provider?.rawValue ?? "本地终端")，\(permissionText)，\(status.usage?.label ?? "上下文未知")")
    }

    private func refreshUsage() {
        monitor?.refresh()
        send("/status")
    }

    private func selectModel(_ model: String) {
        switch provider {
        case .codex:
            send("/model \(model)")
        case .claude:
            send("/model \(model)")
        case .pi:
            session.terminalView.window?.makeFirstResponder(session.terminalView)
            session.terminalView.sendText("/model \(model)\r")
            feedback = "已发送 /model \(model)"
        default:
            feedback = "当前 CLI 无模型选择命令"
        }
    }

    private func selectPermission(_ permission: String) {
        guard let provider else { return }
        switch provider {
        case .codex:
            send("/permissions \(permission)")
        case .claude:
            feedback = "Claude 权限需在启动时设置：\(permission)"
        default:
            feedback = "当前 CLI 无可选权限"
        }
    }

    private func send(_ command: String) {
        guard provider != nil else {
            feedback = "当前 CLI 不支持此控制命令"
            return
        }
        session.terminalView.window?.makeFirstResponder(session.terminalView)
        session.sendTextAndClearAttachments(command + "\r")
        feedback = "已发送 \(command)"
    }

    private static let highUsagePercent: Double = 80
    private static let criticalUsagePercent: Double = 95
}

private struct ContextUsageDetailsCard: View {
    let status: ContextUsageStatus
    let samples: [ContextUsageSample]
    let session: TerminalSession
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("上下文明细")
                .font(.system(size: 11, weight: .semibold))
            if let usage = status.usage {
                detailRow("已用", "\(usage.used.formatted()) tok")
                if let window = usage.window {
                    detailRow("窗口", "\(window.formatted()) tok")
                }
                if let percent = usage.percent {
                    detailRow("占比", "\(Int(percent))%")
                }
            } else {
                Text("该会话文件还没有可读的用量记录")
                    .font(.system(size: 10))
                    .foregroundStyle(ThemePalette.tertiaryText)
            }
            if let modelID = status.modelID {
                detailRow("模型", modelID)
            }
            detailRow("会话", session.conversation?.sessionID ?? "—")
            if samples.count >= 2, samples.contains(where: { $0.percent != nil }) {
                trendChart
                if let compactedAt = status.compactedAt {
                    Text("上次压缩 \(compactedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.system(size: 9))
                        .foregroundStyle(ThemePalette.tertiaryText)
                }
            }
            Button("重读用量并刷新 CLI 状态") { onRefresh() }
                .font(.system(size: 10))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The window's fill over the tab's recent readings; the ruler marks the newest compaction.
    private var trendChart: some View {
        Chart {
            ForEach(Array(samples.enumerated()), id: \.offset) { _, sample in
                if let percent = sample.percent {
                    LineMark(x: .value("时间", sample.date), y: .value("占比", percent))
                        .foregroundStyle(ThemePalette.warningText)
                    PointMark(x: .value("时间", sample.date), y: .value("占比", percent))
                        .symbolSize(12)
                        .foregroundStyle(ThemePalette.warningText)
                }
            }
            if let compactedAt = status.compactedAt,
                let oldest = samples.first(where: { $0.percent != nil })?.date,
                compactedAt >= oldest
            {
                RuleMark(x: .value("压缩", compactedAt))
                    .foregroundStyle(ThemePalette.errorText)
            }
        }
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: .dateTime.hour().minute())
                    .font(.system(size: 8))
            }
        }
        .frame(height: 72)
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(ThemePalette.tertiaryText)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(ThemePalette.secondaryText)
                .textSelection(.enabled)
        }
    }
}
