import Foundation
import simd

/// 把「太阳位置（ENU 地理系）」转换为「ARKit 世界系指向太阳的单位向量」。
///
/// 坐标系约定（见设计文档 G.1）：
/// - ENU 中间系：East=+X、North=+Y、Up=+Z（地理北向，方位角从北顺时针）。
/// - ARKit 世界系（`worldAlignment = .gravityAndHeading` 由 GPS+指南针对齐真北）：
///   East=+X、Up=+Y、North=-Z（South=+Z）。
///
/// 因此 AR_world = (East, Up, -North)，只需由高度角/方位角直接映射，
/// 不再需要指南针 `trueHeading` 与首帧相机偏航 `initialYaw`（它们已由
/// `gravityAndHeading` 在世界系层面完成对齐）。
/// 返回 ARKit 世界系（米）下**指向太阳**的单位向量。
public struct SunVectorConverter: Sendable {

    public init() {}

    /// 由太阳高度角与方位角直接计算 ARKit 世界系指向太阳的单位向量。
    ///
    /// - `altitude`：太阳高度角（度，地平线以上为正）。
    /// - `azimuth`：太阳方位角（度，从正北顺时针）。
    ///
    /// 推导：
    /// 1. ENU 指向太阳单位向量 (E, N, U) = (cosα·sinβ, cosα·cosβ, sinα)。
    /// 2. 映射 ENU→gravityAndHeading 世界系：(E, U, -N)。
    public func convert(position: SolarPosition) -> SIMD3<Float> {
        let deg2rad = Float.pi / 180.0

        let alpha = Float(position.altitude) * deg2rad   // 高度角
        let beta  = Float(position.azimuth)   * deg2rad   // 方位角（从北顺时针）

        // ENU 指向太阳单位向量。
        let e = cos(alpha) * sin(beta)
        let n = cos(alpha) * cos(beta)
        let u = sin(alpha)

        // ENU (E, N, U) -> gravityAndHeading 世界系 (E, U, -N)。
        return SIMD3<Float>(e, u, -n)
    }
}
