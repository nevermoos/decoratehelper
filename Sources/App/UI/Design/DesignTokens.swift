import SwiftUI

/// 设计 token：与 Ardot「DecorateHelper」交互稿对齐
/// 深色背景 + teal 强调 + 玻璃拟态卡片 + 三级文字层级
enum DesignTokens {

    // MARK: - 色彩

    /// 页面深色背景（接近 #0A0E14）
    static let background = Color(hex: "#0A0E14")

    /// 卡片 / 浮层底色（深色玻璃）
    static let surface = Color(hex: "#121821")

    /// 主强调色 teal（#2DD4BF）
    static let accent = Color(hex: "#2DD4BF")

    /// 强调色按下态
    static let accentPressed = Color(hex: "#22B8A6")
    static let sunlight = Color(hex: "#F5BC55")

    /// 危险 / 删除（#F87171）
    static let danger = Color(hex: "#F87171")

    /// 一级文字（主标题、正文）
    static let textPrimary = Color(hex: "#E8ECF1")

    /// 二级文字（副标题、说明）
    static let textSecondary = Color(hex: "#9AA6B2")

    /// 三级文字（最弱说明）
    static let textTertiary = Color(hex: "#5E6B78")

    /// 玻璃卡片描边
    static let hairline = Color.white.opacity(0.10)

    // MARK: - 玻璃卡片样式

    /// 半透明玻璃卡片背景
    static let glassFill = Color.white.opacity(0.06)
    static let glassFillStrong = Color.white.opacity(0.09)

    // MARK: - 圆角

    static let radiusL: CGFloat = 26
    static let radiusM: CGFloat = 18
    static let radiusS: CGFloat = 12
    static let radiusPill: CGFloat = 999

    // MARK: - 间距

    static let padL: CGFloat = 24
    static let padM: CGFloat = 16
    static let padS: CGFloat = 12

    // MARK: - 字体

    static let titleHero: CGFloat = 34
    static let title1: CGFloat = 24
    static let title2: CGFloat = 19
    static let body: CGFloat = 15
    static let callout: CGFloat = 13
    static let caption: CGFloat = 12
    static let micro: CGFloat = 11
}

// MARK: - Color 扩展

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int = UInt64(0)
        Scanner(string: h).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch h.count {
        case 6:
            a = 255; r = (int >> 16) & 0xFF; g = (int >> 8) & 0xFF; b = int & 0xFF
        case 8:
            a = (int >> 24) & 0xFF; r = (int >> 16) & 0xFF; g = (int >> 8) & 0xFF; b = int & 0xFF
        default:
            a = 255; r = 0; g = 0; b = 0
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
