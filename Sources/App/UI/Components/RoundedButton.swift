import SwiftUI

/// 圆角主按钮：支持图标与多种样式，兼容旧 `RoundedButton(title:action:)` 调用。
struct RoundedButton: View {
    enum Style {
        case primary, secondary, glass, danger
    }

    let title: String
    let icon: String?
    let style: Style
    let action: () -> Void

    init(title: String,
         icon: String? = nil,
         style: Style = .primary,
         action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.style = style
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: DesignTokens.body, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: DesignTokens.body, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(background)
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        switch style {
        case .primary: return Color.black
        case .secondary, .glass: return DesignTokens.textPrimary
        case .danger: return DesignTokens.danger
        }
    }

    @ViewBuilder
    private var background: some View {
        switch style {
        case .primary:  DesignTokens.accent
        case .secondary: DesignTokens.glassFill
        case .glass:    Color.clear.background(.ultraThinMaterial)
        case .danger:   DesignTokens.danger.opacity(0.12)
        }
    }

    private var strokeColor: Color {
        switch style {
        case .primary: return .clear
        case .secondary: return DesignTokens.hairline
        case .glass: return DesignTokens.hairline
        case .danger: return DesignTokens.danger.opacity(0.35)
        }
    }
}
