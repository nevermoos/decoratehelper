import SwiftUI

/// 毛玻璃半透明卡片封装。
struct GlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.radiusCard, style: .continuous)
                    .stroke(Color.white.opacity(0.25), lineWidth: 1)
            )
    }
}
