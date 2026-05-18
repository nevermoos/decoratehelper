import Foundation
import RealityKit
import ARKit
import UIKit

/// 主线程绑定的 AR 会话管理：平面检测、可视化高亮、家具放置。
@MainActor
@Observable
final class ARSessionManager: NSObject {
    let arView: ARView

    var isScanning: Bool = true
    var planeCount: Int = 0

    private var placedEntities: [ModelEntity] = []
    private var planeMeshes: [UUID: ModelEntity] = [:]
    private var selectionBox: Entity?

    private let delegateBridge: ARDelegateBridge

    override init() {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        self.arView = arView
        self.delegateBridge = ARDelegateBridge()
        super.init()
        delegateBridge.manager = self
        arView.session.delegate = delegateBridge
        configure()
    }

    func configure() {
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        configuration.environmentTexturing = .automatic
        arView.session.run(configuration, options: [])
    }

    func start() {
        isScanning = true
        configure()
    }

    func pause() {
        arView.session.pause()
        isScanning = false
    }

    /// 在给定世界变换处放置一件家具，返回其根实体。
    @discardableResult
    func place(_ item: FurnitureItem, at transform: matrix_float4x4) -> ModelEntity {
        let entity = item.buildEntity()
        // 生成碰撞形状，使屏幕点击的射线能命中该家具（用于编辑栏选中）。
        try? entity.generateCollisionShapes(recursive: true)
        let anchor = AnchorEntity(world: transform)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)
        placedEntities.append(entity)
        return entity
    }

    func placed() -> [ModelEntity] {
        placedEntities
    }

    /// 屏幕点击命中已放置的家具：返回其根实体。
    /// 命中结果可能是家具的某个子网格，因此向上回溯父链，
    /// 直到匹配 `placedEntities` 中记录的根实体。
    func furnitureEntity(at point: CGPoint) -> ModelEntity? {
        guard let hit = arView.entity(at: point) else { return nil }
        var current: Entity? = hit
        while let node = current {
            if let root = node as? ModelEntity,
               placedEntities.contains(where: { $0.id == root.id }) {
                return root
            }
            current = node.parent
        }
        return nil
    }

    /// 从场景与已放置列表中移除一件家具。
    func remove(_ entity: ModelEntity) {
        entity.removeFromParent()
        placedEntities.removeAll { $0.id == entity.id }
    }

    // MARK: - 选择框（选中家具时的可视化边框）

    /// 为指定家具显示选择框（线框），并使其可被射线命中以保持选中态。
    func showSelectionBox(for entity: ModelEntity) {
        hideSelectionBox()
        let bb = entity.visualBounds(recursive: true, relativeTo: entity)
        let extents = bb.max - bb.min
        let center = (bb.max + bb.min) * 0.5
        let box = makeWireframeBox(extents: extents, color: .systemYellow)
        box.position = center
        entity.addChild(box)
        // 让线框可被射线命中，避免点线框反而取消选中。
        try? box.generateCollisionShapes(recursive: true)
        selectionBox = box
    }

    /// 移除当前选择框。
    func hideSelectionBox() {
        selectionBox?.removeFromParent()
        selectionBox = nil
    }

    /// 拍照时临时隐藏/恢复选择框（避免拍进照片）。
    func setSelectionHidden(_ hidden: Bool) {
        selectionBox?.isEnabled = !hidden
    }

    /// 用 12 条棱拼出与 extents 同尺寸的线框盒。
    private func makeWireframeBox(extents: SIMD3<Float>, color: UIColor) -> Entity {
        let box = Entity()
        let material = UnlitMaterial(color: color)
        let t: Float = 0.015
        let hx = extents.x / 2
        let hy = extents.y / 2
        let hz = extents.z / 2

        // 沿 X 的 4 条棱（固定 y,z 为 ±hy,±hz）
        for sy in [-1, 1] {
            for sz in [-1, 1] {
                let edge = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(extents.x, t, t)),
                    materials: [material]
                )
                edge.position = SIMD3<Float>(0, Float(sy) * hy, Float(sz) * hz)
                box.addChild(edge)
            }
        }
        // 沿 Y 的 4 条棱（固定 x,z 为 ±hx,±hz）
        for sx in [-1, 1] {
            for sz in [-1, 1] {
                let edge = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(t, extents.y, t)),
                    materials: [material]
                )
                edge.position = SIMD3<Float>(Float(sx) * hx, 0, Float(sz) * hz)
                box.addChild(edge)
            }
        }
        // 沿 Z 的 4 条棱（固定 x,y 为 ±hx,±hy）
        for sx in [-1, 1] {
            for sy in [-1, 1] {
                let edge = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(t, t, extents.z)),
                    materials: [material]
                )
                edge.position = SIMD3<Float>(Float(sx) * hx, Float(sy) * hy, 0)
                box.addChild(edge)
            }
        }
        return box
    }

    // MARK: - 拍照辅助

    /// 拍照时隐藏/恢复检测到的平面半透明高亮，使其不被拍进照片。
    func setPlanesHidden(_ hidden: Bool) {
        for mesh in planeMeshes.values {
            mesh.isEnabled = !hidden
        }
    }

    // MARK: - 平面回调（由 delegate bridge 在 MainActor 调用）

    fileprivate func handleAdded(_ anchors: [ARAnchor]) {
        for anchor in anchors {
            if let plane = anchor as? ARPlaneAnchor {
                addPlaneMesh(for: plane)
                planeCount += 1
            }
        }
    }

    fileprivate func handleUpdated(_ anchors: [ARAnchor]) {
        for anchor in anchors {
            if let plane = anchor as? ARPlaneAnchor, planeMeshes[plane.identifier] != nil {
                // 平面细化时位置由 AnchorEntity 自动跟随；尺寸变化在 P0 不做实时重建。
                _ = plane
            }
        }
    }

    private func addPlaneMesh(for plane: ARPlaneAnchor) {
        let extent = plane.planeExtent
        let mesh = MeshResource.generatePlane(width: extent.width, height: extent.height)
        var material = SimpleMaterial(color: .gray, roughness: 1.0, isMetallic: false)
        material.color = SimpleMaterial.BaseColor(
            tint: UIColor.systemTeal.withAlphaComponent(0.25),
            texture: nil
        )
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.orientation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))

        let anchorEntity = AnchorEntity(anchor: plane)
        anchorEntity.addChild(entity)
        arView.scene.addAnchor(anchorEntity)
        planeMeshes[plane.identifier] = entity
    }
}

/// ARSessionDelegate 桥接。
/// 桥接类本身保持非隔离（否则与 ARSessionDelegate 这一非隔离协议冲突）；
/// 方法标注 @MainActor，并配合 @preconcurrency 一致性声明，允许在回调中直接转发到
/// MainActor 的 manager。ARKit 在后台线程调用这些回调，但本 P0 仅做轻量平面反馈，
/// 后续如需严格线程安全可改为显式 hop（见备注）。
private final class ARDelegateBridge: NSObject {
    weak var manager: ARSessionManager?

    @MainActor
    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        manager?.handleAdded(anchors)
    }

    @MainActor
    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        manager?.handleUpdated(anchors)
    }
}

extension ARDelegateBridge: @preconcurrency ARSessionDelegate {}
