import SwiftUI

/// 统一设计令牌：颜色引用 Assets 色集，不直接写 hex。
enum DesignTokens {
    static let radiusCard: CGFloat = 20
    static let radiusButton: CGFloat = 14
    static let blurGlass: CGFloat = 20
    static let animationQuick: Double = 0.25

    static let background = Color("Background")
    static let surface = Color("Surface")
    static let primary = Color("Primary")
    static let accent = Color("AccentColor")
}
