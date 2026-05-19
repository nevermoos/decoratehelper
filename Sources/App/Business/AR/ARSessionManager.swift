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

    /// 已放置家具（实例 ID → 根实体），由 FurnitureSceneRenderer 协议维护，唯一真相源在 FurnitureStore。
    private var entities: [UUID: ModelEntity] = [:]
    /// 每件家具对应的锚点，便于在删除/清空时彻底移除。
    private var furnitureAnchors: [UUID: AnchorEntity] = [:]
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
        // LiDAR 设备开启网格重建：显著提升地面/平面的识别成功率与稳定性。
        // 非 LiDAR 设备自动跳过，行为不变（仅依赖平面检测）。
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            configuration.sceneReconstruction = .meshWithClassification
        }
        // 弱光/纹理稀疏场景下保持自动对焦，增强特征提取与建图质量。
        configuration.isAutoFocusEnabled = true
        // 重力对齐使水平地面更稳定、更易被正确识别为 horizontal 平面。
        configuration.worldAlignment = .gravity
        arView.session.run(configuration, options: [])
        // 确保 RealityKit 自动接触阴影（grounding shadows）开启，使家具在检测到的地面上投下阴影，避免「悬空感」。
        arView.renderOptions = arView.renderOptions.subtracting(.disableGroundingShadows)
    }

    func start() {
        isScanning = true
        configure()
    }

    func pause() {
        arView.session.pause()
        isScanning = false
    }

    /// 屏幕点击命中已放置的家具：返回其根实体。
    /// 命中结果可能是家具的某个子网格，因此向上回溯父链，
    /// 直到匹配 `placedEntities` 中记录的根实体。
    func furnitureEntity(at point: CGPoint) -> ModelEntity? {
        guard let hit = arView.entity(at: point) else { return nil }
        var current: Entity? = hit
        while let node = current {
            if let root = node as? ModelEntity,
               entities.values.contains(where: { $0 === root }) {
                return root
            }
            current = node.parent
        }
        return nil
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

    // MARK: - FurnitureSceneRenderer（状态 → 场景 单向同步）

    /// 新增一件家具：用其元数据程序化生成实体，挂到 identity 锚点
    /// （实体自身持有世界变换，便于拖拽手势直接改写 entity.transform 且不影响状态层）。
    @discardableResult
    func addFurniture(_ item: PlacedFurniture) -> ModelEntity {
        let entity = item.item.buildEntity()
        try? entity.generateCollisionShapes(recursive: true)
        entity.transform = item.transform.toTransform()

        let anchor = AnchorEntity(world: matrix_identity_float4x4)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)

        entities[item.id] = entity
        furnitureAnchors[item.id] = anchor
        attachDragGesture(to: entity)
        return entity
    }

    /// 现有家具变换变化后同步到场景：保留当前世界位置（可能已被拖拽改变），仅更新朝向与缩放。
    func updateFurniture(_ item: PlacedFurniture) {
        guard let entity = entities[item.id] else { return }
        entity.setOrientation(simd_quatf(angle: item.transform.yawRadians, axis: SIMD3<Float>(0, 1, 0)),
                              relativeTo: nil)
        entity.setScale(SIMD3<Float>(repeating: item.transform.scale), relativeTo: nil)
    }

    /// 按实例 ID 移除家具及其锚点。
    func removeFurniture(id: UUID) {
        if let entity = entities.removeValue(forKey: id) {
            // 选择框作为该实体的子节点会随父节点一起移除。
            entity.removeFromParent()
        }
        if let anchor = furnitureAnchors.removeValue(forKey: id) {
            arView.scene.removeAnchor(anchor)
        }
        hideSelectionBox()
    }

    /// 清空所有家具。
    func clearFurniture() {
        for (_, entity) in entities { entity.removeFromParent() }
        for (_, anchor) in furnitureAnchors { arView.scene.removeAnchor(anchor) }
        entities.removeAll()
        furnitureAnchors.removeAll()
        hideSelectionBox()
    }

    func entity(for id: UUID) -> ModelEntity? { entities[id] }

    /// 由任意命中实体（可能是子网格）反查其根家具的实例 ID。
    func id(for entity: ModelEntity) -> UUID? {
        entities.first(where: { $0.value === entity })?.key
    }

    /// 安装 RealityKit 内置平移手势：拖拽即在场景中移动家具。
    private func attachDragGesture(to entity: ModelEntity) {
        arView.installGestures([.translation], for: entity)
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
            if let plane = anchor as? ARPlaneAnchor,
               let entity = planeMeshes[plane.identifier] {
                // 平面被 ARKit 细化（尺寸随时间扩展）时同步更新可视化网格，
                // 让用户直观看到地面随扫描逐渐"长出来"，强化识别反馈。
                let extent = plane.planeExtent
                entity.model?.mesh = MeshResource.generatePlane(width: extent.width, height: extent.height)
            }
        }
    }

    private func addPlaneMesh(for plane: ARPlaneAnchor) {
        let extent = plane.planeExtent
        let mesh = MeshResource.generatePlane(width: extent.width, height: extent.height)
        var material = SimpleMaterial(color: .gray, roughness: 1.0, isMetallic: false)
        material.color = SimpleMaterial.BaseColor(
            tint: UIColor.systemTeal.withAlphaComponent(0.32),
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

/// ARSessionManager 作为 FurnitureSceneRenderer：把 FurnitureStore 的状态同步到 RealityKit 场景。
/// 该协议本身未隔离，但实现跑在 MainActor；用 @preconcurrency 兼容（同 ARDelegateBridge 的桥接方式）。
extension ARSessionManager: @preconcurrency FurnitureSceneRenderer {}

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
