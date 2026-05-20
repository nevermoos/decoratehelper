import Foundation

/// 地理位置值类型：纬度、经度、时区。
///
/// 时区用于把「年积日 + 时:分」折算为当地真太阳时（含夏令时），是 NOAA 算法的关键输入。
public struct GeoLocation: Sendable, Equatable {
    public let latitude: Double   // 度，北正南负
    public let longitude: Double  // 度，东正西负
    public let timeZone: TimeZone

    public init(latitude: Double, longitude: Double, timeZone: TimeZone) {
        self.latitude = latitude
        self.longitude = longitude
        self.timeZone = timeZone
    }
}
