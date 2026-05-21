import XCTest
import simd
@testable import decorateHelper

/// 验证基础几何：`rayPlaneIntersection` 与 `Polygon3D.area`。
final class GeometryTypesTests: XCTestCase {

    func testRayPlaneIntersection() {
        let plane = Plane3D(point: SIMD3<Float>(0, 0, 0), normal: SIMD3<Float>(0, 1, 0))
        let origin = SIMD3<Float>(0, 2, 0)
        let direction = SIMD3<Float>(0, -1, 0)
        let hit = rayPlaneIntersection(origin: origin, direction: direction, plane: plane)
        XCTAssertNotNil(hit)
        if let hit {
            XCTAssertEqual(hit.x, 0, accuracy: 1e-5)
            XCTAssertEqual(hit.y, 0, accuracy: 1e-5)
            XCTAssertEqual(hit.z, 0, accuracy: 1e-5)
        }
    }

    func testRayParallelToPlaneReturnsNil() {
        let plane = Plane3D(point: SIMD3<Float>(0, 0, 0), normal: SIMD3<Float>(0, 1, 0))
        let origin = SIMD3<Float>(0, 2, 0)
        let direction = SIMD3<Float>(1, 0, 0) // 平行于地板
        let hit = rayPlaneIntersection(origin: origin, direction: direction, plane: plane)
        XCTAssertNil(hit)
    }

    func testPolygonAreaUnitSquare() {
        // XZ 平面上的单位正方形，面积应为 1.0。
        let polygon = Polygon3D(vertices: [
            SIMD3<Float>(0, 0, 0),
            SIMD3<Float>(1, 0, 0),
            SIMD3<Float>(1, 0, 1),
            SIMD3<Float>(0, 0, 1)
        ])
        XCTAssertEqual(polygon.area(), 1.0, accuracy: 1e-5)
    }

    func testPolygonAreaVerticalRectangle() {
        // 竖直墙面上的 2×1 矩形（在 x=0 平面），面积应为 2.0。
        let polygon = Polygon3D(vertices: [
            SIMD3<Float>(0, 0, 0),
            SIMD3<Float>(0, 2, 0),
            SIMD3<Float>(0, 2, 1),
            SIMD3<Float>(0, 0, 1)
        ])
        XCTAssertEqual(polygon.area(), 2.0, accuracy: 1e-5)
    }

    func testPolygonAreaInsufficientVertices() {
        let polygon = Polygon3D(vertices: [SIMD3<Float>(0, 0, 0), SIMD3<Float>(1, 0, 0)])
        XCTAssertEqual(polygon.area(), 0.0)
    }
}
