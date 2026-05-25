import Foundation
import simd
import RealityKit
import UIKit

/// 在墙面渲染窗户勾选的可视化：每次点击焦点处放置一个红色小球标记，
/// 集齐 4 个焦点后用蓝色近乎不透明材质勾勒并填充窗户区域。
///
/// - `init(arView:)`：在共享 `ARView` 场景中挂一个世界原点 `AnchorEntity` 作为容器。
/// - `addFocusMarker(at:)`：在点击的世界坐标处放置红色小球，明确显示焦点位置。
/// - `renderWindow(vertices:)`：4 个焦点勾勒窗户轮廓并以蓝色填充（双面绕序，保证房间一侧可见）。
/// - `reset()`：移除全部焦点标记与窗户填充，供完全重置 / 下一个房间使用。
@MainActor
final class WindowRenderer {

    private var anchorEntity: AnchorEntity?
    private var markerEntities: [ModelEntity] = []
    private var windowEntity: ModelEntity?

    init(anchor: AnchorEntity) {
        self.anchorEntity = anchor
    }

    /// 在点击焦点处放置红色小球标记。
    func addFocusMarker(at point: SIMD3<Float>) {
        guard let anchorEntity else { return }
        let mesh = MeshResource.generateSphere(radius: 0.025)
        var material = PhysicallyBasedMaterial()
        material.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor.systemRed)
        material.roughness = 0.4
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = point
        anchorEntity.addChild(entity)
        markerEntities.append(entity)
    }

    /// 移除最近一个焦点标记（撤销时调用）。
    func removeLastMarker() {
        if let last = markerEntities.popLast() {
            last.removeFromParent()
        }
    }

    /// 用 4 个焦点勾勒窗户轮廓并以蓝色近乎不透明材质填充。
    /// 顶点不足 4 个时清除填充。
    func renderWindow(vertices: [SIMD3<Float>]) {
        guard let anchorEntity else { return }
        guard vertices.count == 4, let mesh = Self.buildQuad(vertices: vertices) else {
            clearWindow()
            return
        }
        let entity = ModelEntity(mesh: mesh, materials: [Self.windowMaterial()])
        windowEntity?.removeFromParent()
        windowEntity = entity
        anchorEntity.addChild(entity)
    }

    /// 清除窗户填充（顶点不足 4 个时）。
    func clearWindow() {
        windowEntity?.removeFromParent()
        windowEntity = nil
    }

    /// 完全重置：移除所有焦点标记与窗户填充。
    func reset() {
        for entity in markerEntities {
            entity.removeFromParent()
        }
        markerEntities.removeAll()
        clearWindow()
    }

    // MARK: - 网格与材质构造

    /// 由 4 个共面顶点构建四边形网格。
    /// 同时给出两种绕序（0,1,2 / 0,2,3 与其反向），使窗户在房间一侧始终可见，
    /// 避免因点击顺序导致正面剔除而看不见填充。
    private static func buildQuad(vertices: [SIMD3<Float>]) -> MeshResource? {
        var descriptor = MeshDescriptor()
        descriptor.positions = MeshBuffer(vertices)
        let indices: [UInt32] = [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]
        descriptor.primitives = .triangles(indices)
        descriptor.materials = .allFaces(0)
        return try? MeshResource.generate(from: [descriptor])
    }

    /// 蓝色、近乎不透明材质，用于窗户区域填充。
    private static func windowMaterial() -> Material {
        var material = PhysicallyBasedMaterial()
        material.baseColor = PhysicallyBasedMaterial.BaseColor(
            tint: UIColor(red: 0.20, green: 0.45, blue: 0.95, alpha: 1.0)
        )
        material.roughness = 0.6
        material.blending = .transparent(opacity: 0.88)
        return material
    }
}
