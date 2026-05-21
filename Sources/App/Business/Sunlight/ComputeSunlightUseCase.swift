import Foundation
import simd

/// 日照计算主编排用例。
///
/// 流程：`SolarCalculating` → `SunVectorConverter` → `SunlightProjection` → `SunlightResult`。
/// 纯编排，无副作用；依赖通过构造注入（`SolarCalculating` / `SunVectorConverter`）。
public struct ComputeSunlightUseCase: Sendable {

    private let calculator: SolarCalculating
    private let converter: SunVectorConverter

    private let projection = SunlightProjection()
    private let sunVisualDistance: Float = 8

    public init(calculator: SolarCalculating = NOAASolarPositionCalculator(),
                converter: SunVectorConverter = SunVectorConverter()) {
        self.calculator = calculator
        self.converter = converter
    }

    public func execute(window: WindowPolygon,
                        query: SolarQuery,
                        location: GeoLocation,
                        floor: Plane3D?) async -> SunlightResult {
        let position = await calculator.compute(location: location, query: query)
        let sunVector = converter.convert(position: position)
        let centroid = window.vertices.isEmpty ? nil : window.vertices.reduce(.zero, +) / Float(window.vertices.count)
        let sunPoint = sunVector.y > 0 && window.state == .confirmed
            ? centroid.map { $0 + sunVector * sunVisualDistance } : nil
        let noSunlight = SunlightResult(solarPosition: position, projectedPolygon: nil,
                                        hasSunlight: false, estimatedArea: nil, sunPoint: sunPoint)
        guard let floor, window.state == .confirmed,
              let projected = projection.project(window: window, sunVector: sunVector, floor: floor) else {
            return noSunlight
        }

        let area = Polygon3D(vertices: projected).area()
        guard area.isFinite, area > 1e-6 else { return noSunlight }
        return SunlightResult(
            solarPosition: position,
            projectedPolygon: projected,
            hasSunlight: true,
            estimatedArea: area,
            sunPoint: sunPoint
        )
    }
}
