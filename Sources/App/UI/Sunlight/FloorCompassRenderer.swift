import Foundation
import simd
import RealityKit
import UIKit

/// 在检测到的地板平面上渲染「地面罗盘」叠加层：以红色 N（北）箭头、蓝色 S（南）箭头
/// 与对应文字标签清晰标注真实地理北向。
///
/// 由于 `ARSessionManager` 已将世界系设为 `gravityAndHeading`（由设备 GPS+指南针对齐真北），
/// ARKit 世界系的 -Z 即指向真北、+Z 指向真南，因此本罗盘直接将 N 朝 -Z、S 朝 +Z，
/// 供用户在扫描首个地板平面后目视确认 N/S 朝向是否正确。
///
/// - `init(arView:)`：在共享 `ARView` 场景挂一个世界原点 `AnchorEntity` 作为容器。
/// - `show(on:)`：在地板平均高度处建立罗盘（N 指向 -Z，S 指向 +Z）。
/// - `hide()` / `reset()`：移除罗盘全部实体（重置 / 下一个房间时调用）。
///
/// 不需要 `@Observable`：罗盘为一次性叠加，状态由 `AppCoordinator` 驱动。
@MainActor
final class FloorCompassRenderer {

    private var anchorEntity: AnchorEntity?
    /// 保存已创建的所有罗盘子实体，便于 `hide()`/`reset()` 统一移除。
    private var compassEntities: [Entity] = []

    init(anchor: AnchorEntity) {
        self.anchorEntity = anchor
    }

    /// 在给定地板平面（取其平均高度 `point.y`）处显示地面罗盘。
    /// 罗盘以世界原点 (0, floorY, 0) 为中心铺平在地面上。
    func show(on plane: Plane3D) {
        guard let anchorEntity else { return }
        // 先清理上一次（如房间重置后同一次会话内重复显示）。
        hide()
        let y = plane.point.y

        // 北箭头（红）：自原点沿 -Z（真北）延伸。
        let northArrow = makeArrowEntity(
            color: .systemRed,
            shaftCenter: SIMD3<Float>(0, 0, -0.25),
            coneCenter: SIMD3<Float>(0, 0, -0.56),
            coneRotationX: -Float.pi / 2
        )
        // 南箭头（蓝）：自原点沿 +Z（真南）延伸。
        let southArrow = makeArrowEntity(
            color: .systemBlue,
            shaftCenter: SIMD3<Float>(0, 0, 0.25),
            coneCenter: SIMD3<Float>(0, 0, 0.56),
            coneRotationX: Float.pi / 2
        )

        // 文字标签：N（红）置于北端、S（蓝）置于南端，平躺朝上可读。
        let northLabel = makeLabel(text: "N", color: .systemRed, z: -0.72)
        let southLabel = makeLabel(text: "S", color: .systemBlue, z: 0.72)

        let entities: [Entity] = [northArrow, southArrow, northLabel, southLabel]
        for entity in entities {
            entity.position.y += y
            anchorEntity.addChild(entity)
            compassEntities.append(entity)
        }
    }

    /// 生成单支箭头（杆 + 锥头）的合并实体。
    private func makeArrowEntity(color: UIColor,
                                 shaftCenter: SIMD3<Float>,
                                 coneCenter: SIMD3<Float>,
                                 coneRotationX: Float) -> Entity {
        let material = UnlitMaterial(color: color)

        let shaft = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.03, height: 0.03, depth: 0.5),
            materials: [material]
        )
        shaft.position = shaftCenter

        let cone = ModelEntity(
            mesh: Self.makeConeMesh(height: 0.12, radius: 0.06),
            materials: [material]
        )
        cone.position = coneCenter
        // 锥默认顶尖朝 +Y，绕 X 旋转使顶尖指向 -Z（北）或 +Z（南）。
        cone.orientation = simd_quatf(angle: coneRotationX, axis: SIMD3<Float>(1, 0, 0))

        let container = Entity()
        container.addChild(shaft)
        container.addChild(cone)
        return container
    }

    /// 手工生成锥体网格（避免依赖 iOS 18 才提供的 `MeshResource.generateCone`）。
    /// 锥尖朝 +Y，圆形底面朝 -Y，`segments` 为底面细分段数。使用 `UnlitMaterial` 时无光照，
    /// 法线朝向仅影响背面剔除，此处已按外向面正确绕序生成。
    private static func makeConeMesh(height: Float, radius: Float, segments: Int = 24) -> MeshResource {
        let h2 = height / 2
        let apex = SIMD3<Float>(0, h2, 0)
        let baseCenter = SIMD3<Float>(0, -h2, 0)
        var positions: [SIMD3<Float>] = [apex, baseCenter]
        var indices: [UInt32] = []
        for i in 0..<segments {
            let a0 = (2 * .pi * Float(i)) / Float(segments)
            let a1 = (2 * .pi * Float(i + 1)) / Float(segments)
            let p0 = SIMD3<Float>(radius * cos(a0), -h2, radius * sin(a0))
            let p1 = SIMD3<Float>(radius * cos(a1), -h2, radius * sin(a1))
            positions.append(p0)
            positions.append(p1)
            let base = UInt32(positions.count - 2) // p0
            let base2 = UInt32(positions.count - 1) // p1
            // 侧面：锥尖 → p1 → p0（外向绕序）。
            indices.append(0)
            indices.append(base2)
            indices.append(base)
            // 底面扇形：底面中心 → p0 → p1（朝下，外向）。
            indices.append(1)
            indices.append(base)
            indices.append(base2)
        }
        var descriptor = MeshDescriptor()
        descriptor.positions = MeshBuffer(positions)
        descriptor.primitives = .triangles(indices)
        return try! MeshResource.generate(from: [descriptor])
    }

    /// 生成平躺在地面、正面朝上（从正上方俯视可读）的文字标签。
    private func makeLabel(text: String, color: UIColor, z: Float) -> ModelEntity {
        let material = UnlitMaterial(color: color)
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.01,
            font: .systemFont(ofSize: 0.22)
        )
        let entity = ModelEntity(mesh: mesh, materials: [material])
        // 绕 X 轴 -π/2：文字由默认正面朝 +Z 翻转为平躺、正面朝上（-Z 指向北，故俯视可读正）。
        entity.orientation = simd_quatf(angle: -Float.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        entity.position = SIMD3<Float>(0, 0, z)
        return entity
    }

    /// 移除罗盘全部实体（无日照 / 重置时）。
    func hide() {
        for entity in compassEntities {
            entity.removeFromParent()
        }
        compassEntities.removeAll()
    }

    /// 完全重置。
    func reset() {
        hide()
    }
}
