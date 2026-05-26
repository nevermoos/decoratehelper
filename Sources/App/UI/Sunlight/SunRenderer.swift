import Foundation
import simd
import RealityKit
import UIKit

/// 在 3D 场景中渲染「太阳」标记：一个黄色发光小球，置于由 `ComputeSunlightUseCase`
/// 算出的太阳位置（`sunPoint`）。让用户在窗户确认后能直观看到太阳所在方向。
///
/// - `init(arView:)`：在共享 `ARView` 场景挂一个世界原点 `AnchorEntity` 作为容器。
/// - `show(at:)`：把太阳球移动到指定世界坐标（球体网格只创建一次，后续仅更新位置，避免滑杆拖动时反复生成）。
/// - `hide()` / `reset()`：移除太阳标记（无日照 / 重置 / 下一个房间时调用）。
@MainActor
final class SunRenderer {

    private var anchorEntity: AnchorEntity?
    private var sunEntity: ModelEntity?
    private var sunMesh: MeshResource?

    init(anchor: AnchorEntity) {
        self.anchorEntity = anchor
    }

    /// 在指定世界坐标显示太阳标记。
    func show(at point: SIMD3<Float>) {
        guard let anchorEntity else { return }
        if let existing = sunEntity {
            existing.position = point
            return
        }
        let mesh = sunMesh ?? MeshResource.generateSphere(radius: 0.18)
        sunMesh = mesh
        var material = PhysicallyBasedMaterial()
        // 明亮黄色，并带自发光以呈现「太阳」质感。
        material.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor.systemYellow)
        material.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: UIColor.systemYellow)
        material.roughness = 0.3
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = point
        sunEntity = entity
        anchorEntity.addChild(entity)
    }

    /// 移除太阳标记（无日照 / 重置时）。
    func hide() {
        sunEntity?.removeFromParent()
        sunEntity = nil
    }

    /// 完全重置。
    func reset() {
        hide()
    }
}
