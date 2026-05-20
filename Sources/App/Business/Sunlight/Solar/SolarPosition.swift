import Foundation

/// 太阳位置输出值类型。
///
/// - `altitude`：太阳高度角（度），0 = 地平线，90 = 天顶，负值表示地平线下。
/// - `azimuth`：太阳方位角（度），约定 0 = 正北，90 = 正东，180 = 正南，270 = 正西，顺时针。
public struct SolarPosition: Sendable, Equatable {
    public let altitude: Double
    public let azimuth: Double

    public init(altitude: Double, azimuth: Double) {
        self.altitude = altitude
        self.azimuth = azimuth
    }
}
