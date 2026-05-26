import Foundation
import simd
import RealityKit
import UIKit

/// 渲染「太阳 → 窗户四角 → 地面交点」的射线光束，让用户清晰看到阳光如何经过窗户
/// 投射到地面、以及地面受光区域（阴影/光斑）是如何形成的。
///
/// 对每个窗角 `i` 绘制两段细光束：
/// 1. 窗外的平行光 → 窗角 `i`（入射光）；
/// 2. 窗角 `i` → 地面交点 `i`（出射光，落到地板形成光斑边界）。
/// 四组光束与 `FloorHighlightRenderer` 的黄色填充多边形共用同一组地面交点，保证视觉一致。
///
/// - `update(sunPoint:corners:groundPoints:)`：传入太阳点、窗角（世界坐标）与地面交点；
///   任一为 nil 或数量不匹配时清除全部光束。
/// - `reset()`：清除全部光束。
@MainActor
final class SunRayRenderer {

    private var anchorEntity: AnchorEntity?
    private var rayEntities: [ModelEntity] = []

    init(anchor: AnchorEntity) {
        self.anchorEntity = anchor
    }

    /// 更新射线。太阳点 / 窗角 / 地面交点任一缺失或数量不匹配则清除光束。
    func update(sunPoint: SIMD3<Float>?,
                corners: [SIMD3<Float>],
                groundPoints: [SIMD3<Float>]?) {
        clearRays()
        guard let sunPoint,
              let groundPoints,
              !corners.isEmpty,
              corners.count == groundPoints.count else {
            return
        }
        let material = Self.rayMaterial()
        for i in 0..<corners.count {
            let corner = corners[i]
            let outgoing = groundPoints[i] - corner
            let length = simd_length(outgoing)
            if length > 1e-4 {
                let incomingLength = min(2, simd_distance(sunPoint, corner))
                addBeam(from: corner - outgoing / length * incomingLength, to: corner, material: material)
            }
            addBeam(from: corner, to: groundPoints[i], material: material)
        }
    }

    /// 完全重置：清除全部光束。
    func reset() {
        clearRays()
    }

    // MARK: - 光束构造

    private func clearRays() {
        for entity in rayEntities {
            entity.removeFromParent()
        }
        rayEntities.removeAll()
    }

    /// 用细长方体（beam）在两个世界点之间绘制一段光束。
    private func addBeam(from: SIMD3<Float>, to: SIMD3<Float>, material: Material) {
        let direction = to - from
        let length = simd_length(direction)
        guard length > 1e-4 else { return }
        // 细长方体，沿 Y 轴方向生成长条，再旋转对齐到 direction。
        let size = SIMD3<Float>(0.012, length, 0.012)
        // Xcode 26 / iOS 26 SDK: `generateBox(size:)` now returns ShapeResource; use the
        // mesh-producing `generateBox(width:height:depth:)` to obtain a MeshResource.
        let mesh = MeshResource.generateBox(width: size.x, height: size.y, depth: size.z)
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = (from + to) * 0.5
        entity.orientation = Self.orientationAligningY(to: simd_normalize(direction))
        rayEntities.append(entity)
        anchorEntity?.addChild(entity)
    }

    /// 计算把局部 +Y 轴旋转到 `dir` 的四元数。
    private static func orientationAligningY(to dir: SIMD3<Float>) -> simd_quatf {
        let up = SIMD3<Float>(0, 1, 0)
        let axis = simd_cross(up, dir)
        let dot = simd_dot(up, dir)
        let axisLength = simd_length(axis)
        if axisLength < 1e-6 {
            // dir 与 +Y 共线：同向不旋转，反向绕 X 轴翻转。
            return dot > 0 ? simd_quatf() : simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
        }
        let axisN = axis / axisLength
        let angle = atan2(axisLength, dot)
        return simd_quatf(angle: angle, axis: axisN)
    }

    private static func rayMaterial() -> Material {
        var material = PhysicallyBasedMaterial()
        // 暖黄色半透明光束，呼应阳光。
        material.baseColor = PhysicallyBasedMaterial.BaseColor(
            tint: UIColor(red: 1.0, green: 0.78, blue: 0.0, alpha: 1.0)
        )
        material.roughness = 0.5
        material.blending = .transparent(opacity: 0.85)
        return material
    }
}
