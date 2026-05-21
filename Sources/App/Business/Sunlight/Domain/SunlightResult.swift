import Foundation
import simd

/// 日照计算结果值类型。
///
/// - `solarPosition`：计算得到的太阳位置（高度角/方位角）。
/// - `projectedPolygon`：窗户沿太阳方向在地板上的投影多边形（ARKit 世界系，米）；
///   太阳在地平线下（无日照）时为 nil。
/// - `hasSunlight`：是否有日照（即 `projectedPolygon != nil`）。
/// - `estimatedArea`：投影面积估算（m²）；无日照时为 nil。
/// - `sunPoint`：用于 3D 渲染的太阳位置（ARKit 世界系，米）。由窗户质心沿太阳向量
///   外推一段可视化距离得到；无地板 / 无窗户时为 nil。
public struct SunlightResult: Sendable, Equatable {
    public let solarPosition: SolarPosition
    public let projectedPolygon: [SIMD3<Float>]?
    public let hasSunlight: Bool
    public let estimatedArea: Double?
    public let sunPoint: SIMD3<Float>?

    public init(solarPosition: SolarPosition,
                projectedPolygon: [SIMD3<Float>]?,
                hasSunlight: Bool,
                estimatedArea: Double?,
                sunPoint: SIMD3<Float>? = nil) {
        self.solarPosition = solarPosition
        self.projectedPolygon = projectedPolygon
        self.hasSunlight = hasSunlight
        self.estimatedArea = estimatedArea
        self.sunPoint = sunPoint
    }
}
