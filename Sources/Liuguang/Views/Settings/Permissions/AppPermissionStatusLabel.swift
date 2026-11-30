import SwiftUI

struct AppPermissionStatusLabel: View {
    let status: AppPermissionStatus
    let isOptional: Bool

    var body: some View {
        let label = Label {
            Text(title)
        } icon: {
            Image(systemName: symbolName).foregroundStyle(symbolColor)
        }
        .font(ThemeFont.callout)
        if let help {
            label.help(help)
        } else {
            label
        }
    }

    private var title: LocalizedStringKey {
        switch status {
        case .allowed: "已允许"
        case .notAllowed: isOptional ? "授权已失效或未开启" : "未允许"
        case .notAskedYet: "尚未询问"
        case .unknown: "无法检查"
        }
    }

    private var symbolName: String {
        switch status {
        case .allowed: "checkmark.circle.fill"
        case .notAllowed: isOptional ? "minus.circle" : "exclamationmark.triangle.fill"
        case .notAskedYet: "circle.dashed"
        case .unknown: "questionmark.circle"
        }
    }

    private var symbolColor: AnyShapeStyle {
        switch status {
        case .allowed: AnyShapeStyle(ThemePalette.live)
        case .notAllowed where !isOptional: AnyShapeStyle(ThemePalette.warning)
        case .notAllowed, .notAskedYet, .unknown: AnyShapeStyle(ThemePalette.secondaryText)
        }
    }

    private var help: LocalizedStringKey? {
        switch status {
        case .allowed: nil
        case .notAllowed where isOptional:
            "更新会让 App 的签名变化，macOS 不再把旧授权用于当前 流光.app。请在系统设置中删除旧的 流光 条目，再打开当前 App 重新授权。"
        case .notAllowed: nil
        case .notAskedYet: "macOS 会在 流光 首次需要它时询问。"
        case .unknown: "macOS 不允许 App 检查。请在系统设置中查找 流光。"
        }
    }
}
