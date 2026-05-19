import SwiftUI

/// 毛玻璃半透明卡片封装（兼容旧 `GlassCard { ... }` 调用，并支持自定义圆角/填色/描边/内边距）。
struct GlassCard<Content: View>: View {
    let radius: CGFloat
    let fill: Color
    let stroke: Color
    let padding: CGFloat
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.init(radius: DesignTokens.radiusM,
                  fill: DesignTokens.glassFill,
                  stroke: DesignTokens.hairline,
                  padding: DesignTokens.padM,
                  content: content)
    }

    init(radius: CGFloat = DesignTokens.radiusM,
         fill: Color = DesignTokens.glassFill,
         stroke: Color = DesignTokens.hairline,
         padding: CGFloat = DesignTokens.padM,
         @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.fill = fill
        self.stroke = stroke
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(fill)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}
