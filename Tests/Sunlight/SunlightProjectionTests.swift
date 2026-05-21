import XCTest
import simd
@testable import decorateHelper

/// 验证日照投影：平行光下窗户向地板投影，以及地平线下返回 nil。
final class SunlightProjectionTests: XCTestCase {

    private let projection = SunlightProjection()
    /// 地板平面：过原点、法线 +Y。
    private let floor = Plane3D(point: SIMD3<Float>(0, 0, 0), normal: SIMD3<Float>(0, 1, 0))

    /// 太阳在正上方（sunVector 指向太阳，y>0），窗户在竖直墙面（x=2）上。
    /// 投影应把每个顶点拍到地板（y=0，x/z 不变）。
    func testProjectionOntoFloor() {
        let sunVector = SIMD3<Float>(0, 1, 0) // 指向正上方（太阳）
        let window = WindowPolygon(vertices: [
            SIMD3<Float>(2, 1.0, -0.5),
            SIMD3<Float>(2, 1.0, 0.5),
            SIMD3<Float>(2, 2.0, 0.5)
        ])

        let projected = projection.project(window: window, sunVector: sunVector, floor: floor)

        XCTAssertNotNil(projected)
        guard let projected else { return }
        XCTAssertEqual(projected.count, 3)
        for (original, projectedPoint) in zip(window.vertices, projected) {
            XCTAssertEqual(projectedPoint.y, 0, accuracy: 1e-5, "投影点应在地板上 y=0")
            XCTAssertEqual(projectedPoint.x, original.x, accuracy: 1e-5)
            XCTAssertEqual(projectedPoint.z, original.z, accuracy: 1e-5)
        }
    }

    func testOnlyIncomingLightReachesFloor() throws {
        let window = WindowPolygon(vertices: [
            SIMD3<Float>(0, 1, 0), SIMD3<Float>(0, 1, 2),
            SIMD3<Float>(0, 2, 2), SIMD3<Float>(0, 2, 0)
        ], roomReference: SIMD3<Float>(1, 1, 1))
        let outsideSun = simd_normalize(SIMD3<Float>(-1, 1, 0))
        let lit = try XCTUnwrap(projection.project(window: window, sunVector: outsideSun, floor: floor))
        XCTAssertEqual(lit[0].x, 1, accuracy: 1e-5)
        XCTAssertEqual(lit[2].x, 2, accuracy: 1e-5)
        XCTAssertEqual(Polygon3D(vertices: lit).area(), 2, accuracy: 1e-5)
        let insideSun = simd_normalize(SIMD3<Float>(1, 1, 0))
        XCTAssertNil(projection.project(window: window, sunVector: insideSun, floor: floor))
    }

    func testCrossedWindowCannotBeConfirmed() {
        var window = WindowPolygon()
        window.add(SIMD3<Float>(0, 1, 0), wallID: "wall")
        window.add(SIMD3<Float>(0, 2, 2), wallID: "other wall")
        XCTAssertEqual(window.vertices.count, 1)
        window.add(SIMD3<Float>(0, 2, 2), wallID: "wall")
        window.add(SIMD3<Float>(0, 1, 2), wallID: "wall")
        window.add(SIMD3<Float>(0, 2, 0), wallID: "wall")
        XCTAssertFalse(window.confirm())
    }

    /// 太阳在地平线下（sunVector.y <= 0）→ 无日照，返回 nil。
    func testNoSunlightWhenSunBelowHorizon() {
        let sunVector = SIMD3<Float>(0, -1, 0) // 指向地下（太阳在地平线下）
        let window = WindowPolygon(vertices: [
            SIMD3<Float>(2, 1.0, -0.5),
            SIMD3<Float>(2, 1.0, 0.5),
            SIMD3<Float>(2, 2.0, 0.5)
        ])

        let projected = projection.project(window: window, sunVector: sunVector, floor: floor)
        XCTAssertNil(projected, "太阳在地平线下应返回 nil（无日照）")
    }

    /// 地板缺失（nil）应返回 nil。
    func testNilFloorReturnsNil() {
        let sunVector = SIMD3<Float>(0, 1, 0)
        let window = WindowPolygon(vertices: [SIMD3<Float>(0, 1, 0), SIMD3<Float>(1, 1, 0), SIMD3<Float>(1, 1, 1)])
        let projected = projection.project(window: window, sunVector: sunVector, floor: Plane3D(point: .zero, normal: .zero))
        // normal 为零向量时 denom≈0，应跳过所有点 → 返回 nil。
        XCTAssertNil(projected)
    }

    /// 点光源投影：太阳足够远时，结果应趋近于平行投影（投影点 x/z 近似窗角）。
    func testProjectThroughSunFarSunApproxParallel() {
        let floor = Plane3D(point: SIMD3<Float>(0, 0, 0), normal: SIMD3<Float>(0, 1, 0))
        let sunPoint = SIMD3<Float>(0, 1000, 0) // 太阳远在正上方
        let window = WindowPolygon(vertices: [SIMD3<Float>(2, 1, 0)])

        let projected = projection.projectThroughSun(window: window, sunPoint: sunPoint, floor: floor)

        XCTAssertNotNil(projected)
        guard let projected else { return }
        XCTAssertEqual(projected.count, 1)
        XCTAssertEqual(projected[0].y, 0, accuracy: 1e-3, "投影点应在地板上 y=0")
        XCTAssertEqual(projected[0].x, 2, accuracy: 0.05, "远太阳时点光源应近似平行投影（x≈窗角 x）")
        XCTAssertEqual(projected[0].z, 0, accuracy: 1e-3)
    }

    /// 点光源投影：太阳在地平线下（sunPoint.y < 地板高度）→ 返回 nil。
    func testProjectThroughSunBelowHorizonReturnsNil() {
        let floor = Plane3D(point: SIMD3<Float>(0, 0, 0), normal: SIMD3<Float>(0, 1, 0))
        let sunPoint = SIMD3<Float>(0, -5, 0) // 太阳在地平线下
        let window = WindowPolygon(vertices: [SIMD3<Float>(2, 1, 0)])

        let projected = projection.projectThroughSun(window: window, sunPoint: sunPoint, floor: floor)
        XCTAssertNil(projected, "太阳在地平线下应返回 nil（无日照）")
    }
}
