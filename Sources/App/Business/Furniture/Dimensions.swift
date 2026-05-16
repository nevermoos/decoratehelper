import Foundation
import RealityKit

/// 真实尺寸。外部元数据用 cm，内部 RealityKit 用米。
struct Dimensions {
    let widthCm: Double
    let depthCm: Double
    let heightCm: Double

    /// 转换为米（SIMD3<Float>，顺序 x=宽 y=高 z=深）。
    func sizeInMeters() -> SIMD3<Float> {
        SIMD3<Float>(Float(widthCm) / 100, Float(heightCm) / 100, Float(depthCm) / 100)
    }
}
