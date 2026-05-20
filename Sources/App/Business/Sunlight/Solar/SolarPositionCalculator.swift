import Foundation

/// 太阳位置计算协议。`Business` 层通过该协议抽象具体算法（如 NOAA），便于测试与替换。
///
/// 约定：
/// - 纯函数、无副作用。
/// - 输入 `GeoLocation.timeZone` 用于把「年积日 + 时:分」折算为当地真太阳时后再计算。
/// - 声明为 `Sendable`，实现类型（如纯 Swift 的 NOAA 计算器）可在任意执行上下文安全持有。
public protocol SolarCalculating: Sendable {
    func compute(location: GeoLocation, query: SolarQuery) async -> SolarPosition
}
