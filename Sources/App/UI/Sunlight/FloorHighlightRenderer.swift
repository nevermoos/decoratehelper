import Foundation
import simd
import RealityKit
import UIKit

/// 在地板渲染阳光照射范围的实时高亮多边形（RealityKit `MeshResource` + `PhysicallyBasedMaterial`）。
///
/// - `init(arView:)`：在共享 `ARView` 的场景中挂一个 `AnchorEntity`（世界原点）。
/// - `update(_:)`：传入地面投影多边形（阳光照射范围）则重建网格并高亮；传 nil 则清除高亮。
///   采用「移除旧实体、新建实体」的增量刷新策略，避免每帧重建整段几何。
///   填充材质为 **黄色、近乎不透明**，随滑杆动态变化实时刷新。
@MainActor
final class FloorHighlightRenderer {

    private var anchorEntity: AnchorEntity?
    private var modelEntity: ModelEntity?

    init(anchor: AnchorEntity) {
        self.anchorEntity = anchor
    }

    /// 更新高亮多边形。`nil` 或顶点不足 3 时清除高亮。
    func update(_ polygon: [SIMD3<Float>]?) {
        guard let anchorEntity else { return }
        guard let polygon, polygon.count >= 3 else {
            modelEntity?.removeFromParent()
            modelEntity = nil
            return
        }
        do {
            let mesh = try Self.makeMesh(from: polygon)
            let entity = ModelEntity(mesh: mesh, materials: [Self.makeMaterial()])
            modelEntity?.removeFromParent()
            modelEntity = entity
            anchorEntity.addChild(entity)
        } catch {
            modelEntity?.removeFromParent()
            modelEntity = nil
        }
    }

    // MARK: - 网格与材质构造

    private static func makeMesh(from polygon: [SIMD3<Float>]) throws -> MeshResource {
        var descriptor = MeshDescriptor()
        let positions = polygon.map { $0 + SIMD3<Float>(0, 0.012, 0) }
        descriptor.positions = MeshBuffer(positions)
        // 以首顶点为中心的扇形三角剖分（适用于凸多边形 / 近似凸的投影）。
        var indices: [UInt32] = []
        for i in 1..<positions.count - 1 {
            indices.append(0)
            indices.append(UInt32(i))
            indices.append(UInt32(i + 1))
            indices += [0, UInt32(i + 1), UInt32(i)]
        }
        descriptor.primitives = .triangles(indices)
        descriptor.materials = .allFaces(0)
        return try MeshResource.generate(from: [descriptor])
    }

    private static func makeMaterial() -> Material {
        var material = PhysicallyBasedMaterial()
        // 阳光照射范围：黄色、近乎不透明（opacity 0.9）。
        material.baseColor = PhysicallyBasedMaterial.BaseColor(
            tint: UIColor(red: 1.0, green: 0.85, blue: 0.10, alpha: 1.0)
        )
        material.roughness = 0.85
        material.blending = .transparent(opacity: 0.58)
        return material
    }
}
