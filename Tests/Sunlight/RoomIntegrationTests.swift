import simd
import XCTest
@testable import decorateHelper

final class RoomIntegrationTests: XCTestCase {
    func testFloorResolverPrefersClassificationAndFallsBackAfterRemoval() {
        let cabinet = UUID()
        let floor = UUID()
        let mesh = UUID()
        var surfaces = RoomSurfaces()
        surfaces.recordHorizontal(id: cabinet, height: 0.9, area: 1, classifiedFloor: false)
        XCTAssertNil(surfaces.floorHeight(cameraHeight: 1.30))
        surfaces.recordHorizontal(id: floor, height: 0.12, area: 2, classifiedFloor: true)
        XCTAssertEqual(surfaces.floorHeight(cameraHeight: 1.3), 0.12)
        surfaces.recordMeshFloor(id: mesh, heightSum: 0, samples: 36)
        XCTAssertEqual(surfaces.floorHeight(cameraHeight: 1.3), 0)
        surfaces.remove(mesh)
        XCTAssertEqual(surfaces.floorHeight(cameraHeight: 1.3), 0.12)
        surfaces.remove(floor)
        XCTAssertNil(surfaces.floorHeight(cameraHeight: 1.3))
    }

    func testFurnitureYawMatchesRealityKitRotation() {
        let transform = FurnitureTransform(yawRadians: .pi / 2)
        let rotated = transform.toTransform().rotation.act(SIMD3<Float>(1, 0, 0))
        XCTAssertEqual(rotated.x, 0, accuracy: 1e-5)
        XCTAssertEqual(rotated.z, -1, accuracy: 1e-5)
    }

    func testDaylightSavingGapUsesTheDisplayedLocalTime() async throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let location = GeoLocation(latitude: 40.71, longitude: -74.01, timeZone: zone)
        let skipped = SolarQuery(year: 2026, dayOfYear: 67, hour: 2, minute: 30)
        let nextHour = SolarQuery(year: 2026, dayOfYear: 67, hour: 3, minute: 30)
        XCTAssertEqual(skipped.toLocalDate(timeZone: zone), nextHour.toLocalDate(timeZone: zone))
        let calculator = NOAASolarPositionCalculator()
        let first = await calculator.compute(location: location, query: skipped)
        let second = await calculator.compute(location: location, query: nextHour)
        XCTAssertEqual(first, second)
    }

    func testEndOfYearIsClampedAndLeapDayIsReachable() {
        let zone = TimeZone(secondsFromGMT: 0)!
        let calendar = SolarQuery.calendar(in: zone)
        let leapDay = SolarQuery(year: 2028, dayOfYear: 60, hour: 12, minute: 0)
        XCTAssertEqual(calendar.component(.day, from: leapDay.toLocalDate(timeZone: zone)), 29)
        let end = SolarQuery(year: 2026, dayOfYear: 366, hour: 12, minute: 0)
        XCTAssertEqual(calendar.component(.month, from: end.toLocalDate(timeZone: zone)), 12)
        XCTAssertEqual(calendar.component(.day, from: end.toLocalDate(timeZone: zone)), 31)
    }

    func testTrueNorthUsesNegativeZ() {
        let vector = SunVectorConverter().convert(position: SolarPosition(altitude: 0, azimuth: 0))
        XCTAssertEqual(vector.x, 0, accuracy: 1e-5)
        XCTAssertEqual(vector.z, -1, accuracy: 1e-5)
    }

    @MainActor
    func testClearingWindowInvalidatesPendingProjection() async throws {
        let study = SunlightStudy(location: SunlightSample.location, floor: SunlightSample.floor,
                                  window: SunlightSample.window, query: SunlightSample.initialQuery)
        study.setClock(minutes: 11 * 60)
        study.clearWindow()
        try await Task.sleep(for: .milliseconds(120))
        XCTAssertNil(study.result)
        XCTAssertTrue(study.window.vertices.isEmpty)
    }
}
