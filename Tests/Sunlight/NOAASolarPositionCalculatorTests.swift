import XCTest
@testable import decorateHelper

/// 验证 NOAA 太阳位置算法对照样例误差 < 0.5°。
final class NOAASolarPositionCalculatorTests: XCTestCase {

    private let calculator = NOAASolarPositionCalculator()

    /// 夏至（年积日 172）北纬 40°、经度 0、UTC 时区，当地正午附近：
    /// 理论太阳高度角 ≈ 90 − |纬度 − 赤纬| ≈ 90 − |40 − 23.44| ≈ 73.44°，
    /// 方位角 ≈ 180°（正南）。校验误差 < 0.5°。
    func testSummerSolsticeSolarNoon() async {
        let location = GeoLocation(latitude: 40.0, longitude: 0.0, timeZone: TimeZone(secondsFromGMT: 0)!)
        let query = SolarQuery(dayOfYear: 172, hour: 12, minute: 0)

        let position = await calculator.compute(location: location, query: query)

        XCTAssertGreaterThan(position.altitude, 0, "正午太阳应在地平线之上")
        XCTAssertEqual(position.altitude, 73.44, accuracy: 0.5,
                       "夏至正午高度角应接近 73.44°，实际 \(position.altitude)")
        // 方位角接近正南（180°），容忍 ±2°。
        let az = position.azimuth
        let diff = min(abs(az - 180.0), 360.0 - abs(az - 180.0))
        XCTAssertLessThan(diff, 2.0, "正午方位角应接近正南 180°，实际 \(az)")
    }

    /// 同一地点午夜：太阳应位于地平线下（高度角为负）。
    func testMidnightBelowHorizon() async {
        let location = GeoLocation(latitude: 40.0, longitude: 0.0, timeZone: TimeZone(secondsFromGMT: 0)!)
        let query = SolarQuery(dayOfYear: 172, hour: 0, minute: 0)

        let position = await calculator.compute(location: location, query: query)

        XCTAssertLessThan(position.altitude, 0, "午夜太阳应在地平线下，实际 \(position.altitude)")
    }

    /// 输出应为有限值，方位角落在 [0,360)。
    func testOutputFiniteAndBounded() async {
        let location = GeoLocation(latitude: 35.0, longitude: 116.0, timeZone: TimeZone(secondsFromGMT: 8 * 3600)!)
        let query = SolarQuery(dayOfYear: 80, hour: 14, minute: 30)

        let position = await calculator.compute(location: location, query: query)

        XCTAssertTrue(position.altitude.isFinite)
        XCTAssertTrue(position.azimuth.isFinite)
        XCTAssertGreaterThanOrEqual(position.azimuth, 0)
        XCTAssertLessThan(position.azimuth, 360)
    }
}
