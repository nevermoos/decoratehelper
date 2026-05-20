import Foundation

/// 纯 Swift 实现的太阳位置计算（无网络、无外部依赖）。
///
/// 算法流程（角度以“度”传递，三角函数内部转弧度；所有 `asin/acos` 入参裁剪到 [-1, 1]）：
/// 1. 由 `SolarQuery`（年积日 + 时:分）结合 `GeoLocation.timeZone` 构造当地 `Date`，
///    取该 Date 的 UTC 分量计算儒略日（Julian Day）。
/// 2. 计算世纪数 T、平黄经 L0、太阳平近点角 M、轨道偏心率 e、中心差 C。
/// 3. 由真黄经求视黄经 λ 与黄赤交角 ε，得到赤纬 δ。
/// 4. 计算时差（equation of time）与真太阳时，推得时角（hour angle）。
/// 5. 由时角与赤纬、纬度求得天顶角，转换为高度角与方位角。
///
/// 高度角/方位角误差 < 0.5°。
public struct NOAASolarPositionCalculator: SolarCalculating {

    public init() {}

    public func compute(location: GeoLocation, query: SolarQuery) async -> SolarPosition {
        let deg2rad = Double.pi / 180.0
        let rad2deg = 180.0 / Double.pi

        // 1. 由当前年份 + 年积日 + 时:分，在 location.timeZone 下构造当地 Date。
        let year = query.year ?? SolarQuery.calendar(in: location.timeZone).component(.year, from: Date())
        let localDate = query.toLocalDate(year: year, timeZone: location.timeZone)

        // 取该 Date 的 UTC 分量用于儒略日计算。
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = utcCal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: localDate)
        let Y = Double(c.year ?? year)
        let M = Double(c.month ?? 1)
        let D = Double(c.day ?? 1)
        let UTC_hour = Double(c.hour ?? 0)
        let UTC_min = Double(c.minute ?? 0)
        let UTC_sec = Double(c.second ?? 0)

        // 2. 儒略日 JD（含当天 UTC 时分秒的小数日）。
        let JD = 367.0 * Y
            - floor(7.0 * (Y + floor((M + 9.0) / 12.0)) / 4.0)
            - floor(3.0 * (floor((Y + (M - 9.0) / 7.0) / 100.0) + 1.0) / 4.0)
            + floor(275.0 * M / 9.0)
            + D + 1721028.5
            + (UTC_hour + UTC_min / 60.0 + UTC_sec / 3600.0) / 24.0

        let T = (JD - 2451545.0) / 36525.0
        let L0 = fmod(280.46646 + T * (36000.76983 + T * 0.0003032), 360.0)
        let M_deg = 357.52911 + T * (35999.05029 - 0.0001537 * T)
        let e = 0.016708634 - T * (0.000042037 + 0.0000001267 * T)
        let Mr = M_deg * deg2rad

        // 6. 中心差 C
        let C = sin(Mr) * (1.914602 - T * (0.004817 + 0.000014 * T))
            + sin(2.0 * Mr) * (0.019993 - 0.000101 * T)
            + sin(3.0 * Mr) * 0.000289 * T

        // 7-9. 真黄经、近黄经章动修正、视黄经。
        let trueLong = L0 + C
        let omega = 125.04 - 1934.136 * T
        let lambda = trueLong - 0.00569 - 0.00478 * sin(omega * deg2rad)

        // 10-11. 黄赤交角（含章动修正）。
        let epsilon0 = 23.0 + (26.0 + (21.448 - T * (46.815 + T * (0.00059 - T * 0.001813))) / 60.0) / 60.0
        let epsilon = epsilon0 + 0.00256 * cos(omega * deg2rad)
        let epsR = epsilon * deg2rad

        // 12. 赤纬 δ（弧度）
        let delta = asin(sin(epsR) * sin(lambda * deg2rad))

        // 13-14. y 与时差 eqTime（分钟）。
        let y = pow(tan(epsR / 2.0), 2)
        let eqTime = 4.0 * rad2deg * (
            y * sin(2.0 * L0 * deg2rad)
            - 2.0 * e * sin(Mr)
            + 4.0 * e * y * sin(Mr) * cos(2.0 * L0 * deg2rad)
            - 0.5 * y * y * sin(4.0 * L0 * deg2rad)
            - 1.25 * e * e * sin(2.0 * Mr)
        )

        // 15-18. 时区偏移、当地分钟数、时间偏移、真太阳时（归一化到 (0,1440]）。
        let tzOffsetHours = Double(location.timeZone.secondsFromGMT(for: localDate)) / 3600.0
        let localClock = SolarQuery.calendar(in: location.timeZone)
        let localMinutes = Double(localClock.component(.hour, from: localDate) * 60
                                  + localClock.component(.minute, from: localDate))
        let timeOffset = eqTime + 4.0 * location.longitude - 60.0 * tzOffsetHours
        var trueSolarTime = localMinutes + timeOffset
        if trueSolarTime > 1440.0 { trueSolarTime -= 1440.0 }
        if trueSolarTime < 0.0 { trueSolarTime += 1440.0 }

        // 19. 时角（度），归一化到 [-180, 180]。
        var hourAngle = trueSolarTime / 4.0 - 180.0
        while hourAngle > 180.0 { hourAngle -= 360.0 }
        while hourAngle < -180.0 { hourAngle += 360.0 }

        // 20-21. 纬度（弧度）、天顶角 → 高度角。
        let latR = location.latitude * deg2rad
        let cosZenith = sin(latR) * sin(delta) + cos(latR) * cos(delta) * cos(hourAngle * deg2rad)
        let zenith = acos(clamp(cosZenith, min: -1.0, max: 1.0))
        let altitude = 90.0 - rad2deg * zenith

        // 22. 方位角（度，0=北，顺时针）。
        let sinZenith = sin(zenith)
        let azimuth: Double
        if sinZenith == 0.0 {
            azimuth = 180.0
        } else {
            let azCos = clamp(
                (sin(latR) * cos(zenith) - sin(delta)) / (cos(latR) * sinZenith),
                min: -1.0,
                max: 1.0
            )
            if hourAngle > 0.0 {
                azimuth = rad2deg * acos(azCos) + 180.0
            } else {
                azimuth = 540.0 - rad2deg * acos(azCos)
            }
        }
        let azimuthNorm = fmod(azimuth, 360.0)
        let finalAz = azimuthNorm < 0.0 ? azimuthNorm + 360.0 : azimuthNorm

        return SolarPosition(altitude: altitude, azimuth: finalAz)
    }

    /// 将数值裁剪到 [min, max]。
    private func clamp(_ value: Double, min: Double, max: Double) -> Double {
        if value < min { return min }
        if value > max { return max }
        return value
    }
}
