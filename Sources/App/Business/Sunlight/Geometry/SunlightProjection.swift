import Foundation
import simd

/// 日照投影：把窗户多边形沿「太阳方向」平行投影到地板平面。
///
/// 平行光模型：太阳极远，光线方向恒为 `sunVector`（单位向量，指向太阳，ARKit 世界系）。
///
/// 约定（见设计文档 SunlightProjection.project 规格）：
/// - 若 `sunVector.y <= 0`（太阳在地平线下）或 `floor` 缺失 → 返回 nil（无日照）。
/// - 否则对 `window.vertices` 每个顶点 P，沿 `-sunVector` 做射线-平面求交得到地面投影点 Q。
/// - 返回按原顶点顺序排列的地面投影多边形。
public struct SunlightProjection: Sendable {

    public init() {}

    public func project(window: WindowPolygon,
                        sunVector: SIMD3<Float>,
                        floor: Plane3D) -> [SIMD3<Float>]? {
        guard sunVector.y > 0, !window.vertices.isEmpty else { return nil }
        if let insideNormal = window.insideNormal, simd_dot(sunVector, insideNormal) >= -1e-6 {
            return nil
        }

        let direction = -sunVector
        let denominator = simd_dot(direction, floor.normal)
        guard abs(denominator) > 1e-6 else { return nil }
        var projected: [SIMD3<Float>] = []
        projected.reserveCapacity(window.vertices.count)
        for vertex in window.vertices {
            let distance = simd_dot(floor.point - vertex, floor.normal) / denominator
            guard distance.isFinite, distance >= 0 else { return nil }
            projected.append(vertex + direction * distance)
        }
        return projected
    }

    /// 点光源投影：从「太阳点」`sunPoint` 经每个窗角发出射线，与地板平面求交得到地面投影点。
    ///
    /// 物理模型（见需求）：太阳（点）→ 窗户四角（锚点）→ 地面交点，四交点围成的区域即阳光照射区。
    /// - `sunPoint.y` 必须高于地板（`floor.point.y`），否则太阳在地平线下 → 返回 nil。
    /// - 对每个窗角 `v`：方向 `d = normalize(v - sunPoint)`，求射线 `sunPoint + d·t` 与 `floor` 的交点；
    ///   要求 `t > 0`（交点在太阳前方），否则认为该角无有效投影 → 整体返回 nil（保证得到完整四边形或空）。
    /// - 返回按原顶点顺序排列的地面投影多边形，与 `window.vertices` 一一对应（供射线渲染复用）。
    public func projectThroughSun(window: WindowPolygon,
                                  sunPoint: SIMD3<Float>,
                                  floor: Plane3D) -> [SIMD3<Float>]? {
        guard sunPoint.y > floor.point.y else { return nil }

        var projected: [SIMD3<Float>] = []
        projected.reserveCapacity(window.vertices.count)

        for vertex in window.vertices {
            let direction = simd_normalize(vertex - sunPoint)
            let denom = simd_dot(direction, floor.normal)
            // 方向与平面平行（罕见，窗角与太阳点等高）时跳过 → 整体无投影。
            guard abs(denom) > 1e-6 else { return nil }
            let t = simd_dot(floor.point - sunPoint, floor.normal) / denom
            // 交点必须在太阳前方（t>0），否则光线射向地板背面 → 无有效投影。
            guard t > 0 else { return nil }
            projected.append(sunPoint + direction * t)
        }

        guard !projected.isEmpty else { return nil }
        return projected
    }
}
