import Foundation
import RealityKit
import ARKit
import UIKit

/// 主线程绑定的 AR 会话管理：平面检测、可视化高亮、家具放置。
@MainActor
@Observable
final class ARSessionManager: NSObject {
    let arView: ARView

    private(set) var isScanning = false
    private(set) var northAligned = false
    private(set) var isTracking = false
    private(set) var sessionMessage: String?
    private(set) var floorPlane: Plane3D?
    private(set) var wallCount = 0

    private var surfaces = RoomSurfaces()
    private var surfaceGuidesVisible = true
    private var planeAnchors: [UUID: AnchorEntity] = [:]

    /// 已放置家具（实例 ID → 根实体），由 FurnitureSceneRenderer 协议维护，唯一真相源在 FurnitureStore。
    private var entities: [UUID: ModelEntity] = [:]
    /// 每件家具对应的锚点，便于在删除/清空时彻底移除。
    private var furnitureAnchors: [UUID: AnchorEntity] = [:]
    private var planeMeshes: [UUID: ModelEntity] = [:]
    private var selectionBox: Entity?

    override init() {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        self.arView = arView
        super.init()
        arView.session.delegateQueue = .main
        arView.session.delegate = self
        arView.renderOptions.remove(.disableGroundingShadows)
    }

    func start(northAligned: Bool) {
        guard !isScanning else { return }
        run(northAligned: northAligned, reset: false)
    }

    func pause() {
        guard isScanning else { return }
        arView.session.pause()
        isScanning = false
        isTracking = false
    }

    func resetRoom(northAligned: Bool) {
        surfaces = RoomSurfaces()
        floorPlane = nil
        wallCount = 0
        for anchor in planeAnchors.values { arView.scene.removeAnchor(anchor) }
        planeAnchors.removeAll()
        planeMeshes.removeAll()
        run(northAligned: northAligned, reset: true)
    }

    private func run(northAligned: Bool, reset: Bool) {
        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = northAligned ? .gravityAndHeading : .gravity
        configuration.planeDetection = [.horizontal, .vertical]
        configuration.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            configuration.sceneReconstruction = .meshWithClassification
        }
        self.northAligned = northAligned
        isScanning = true
        isTracking = false
        sessionMessage = nil
        arView.session.run(configuration, options: reset ? [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction] : [])
    }

    func furnitureFloorPoint(at screenPoint: CGPoint) -> SIMD3<Float>? {
        guard isTracking, let floorPlane else { return nil }
        let hits = arView.raycast(from: screenPoint, allowing: .existingPlaneGeometry, alignment: .horizontal)
        if let point = hits.map(\.worldTransform.translation).first(where: { abs($0.y - floorPlane.point.y) < 0.12 }) {
            return SIMD3(point.x, floorPlane.point.y, point.z)
        }
        // A classified LiDAR floor can be ready before ARKit emits a plane anchor.
        // Restrict the fallback to an estimated horizontal surface near that floor.
        let estimates = arView.raycast(from: screenPoint, allowing: .estimatedPlane, alignment: .horizontal)
        guard let point = estimates.map(\.worldTransform.translation)
            .first(where: { abs($0.y - floorPlane.point.y) < 0.08 }) else { return nil }
        return SIMD3(point.x, floorPlane.point.y, point.z)
    }

    struct WallHit {
        let point: SIMD3<Float>
        let anchorID: UUID
        let camera: SIMD3<Float>
    }

    func wallHit(at screenPoint: CGPoint, on wallID: String) -> WallHit? {
        guard isTracking, let frame = arView.session.currentFrame else { return nil }
        let target: ARRaycastQuery.Target = wallID.isEmpty ? .existingPlaneGeometry : .existingPlaneInfinite
        for hit in arView.raycast(from: screenPoint, allowing: target, alignment: .vertical) {
            guard let wall = hit.anchor as? ARPlaneAnchor,
                  wallID.isEmpty || wall.identifier.uuidString == wallID else { continue }
            return .init(point: hit.worldTransform.translation, anchorID: wall.identifier,
                         camera: frame.camera.transform.translation)
        }
        return nil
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
        return entity
    }

    /// All transforms are applied from the store, including floor-constrained drags.
    func updateFurniture(_ item: PlacedFurniture) {
        entities[item.id]?.transform = item.transform.toTransform()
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

    func setPlanesHidden(_ hidden: Bool) {
        surfaceGuidesVisible = !hidden
        for mesh in planeMeshes.values { mesh.isEnabled = !hidden }
    }

    private func updateSurfaces(_ anchors: [ARAnchor]) {
        guard isScanning else { return }
        for anchor in anchors {
            if let plane = anchor as? ARPlaneAnchor {
                surfaces.updatePlane(plane)
                updateGuide(for: plane)
            } else if let mesh = anchor as? ARMeshAnchor {
                surfaces.updateMesh(mesh)
            }
        }
        refreshSurfaces()
    }

    private func refreshSurfaces() {
        wallCount = surfaces.walls.count
        let cameraHeight = arView.session.currentFrame?.camera.transform.translation.y
        let candidate = surfaces.floorHeight(cameraHeight: cameraHeight)
        if let candidate {
            if let floorPlane, abs(floorPlane.point.y - candidate) < 0.008 { return }
            floorPlane = Plane3D(point: SIMD3(0, candidate, 0), normal: SIMD3(0, 1, 0))
        } else {
            floorPlane = nil
        }
    }

    private func updateGuide(for plane: ARPlaneAnchor) {
        let extent = plane.planeExtent
        guard extent.width > 0.02, extent.height > 0.02 else { return }
        let mesh = MeshResource.generatePlane(width: extent.width, depth: extent.height)
        let entity: ModelEntity
        if let existing = planeMeshes[plane.identifier] {
            existing.model?.mesh = mesh
            entity = existing
        } else {
            let tint: UIColor = plane.alignment == .vertical ? .systemBlue : .systemTeal
            entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: tint.withAlphaComponent(0.17))])
            let anchor = AnchorEntity(anchor: plane)
            anchor.addChild(entity)
            planeMeshes[plane.identifier] = entity
            planeAnchors[plane.identifier] = anchor
            arView.scene.addAnchor(anchor)
        }
        entity.position = plane.center + SIMD3(0, 0.004, 0)
        entity.orientation = simd_quatf(angle: extent.rotationOnYAxis, axis: SIMD3(0, 1, 0))
        entity.isEnabled = surfaceGuidesVisible
    }
}

extension ARSessionManager: FurnitureSceneRenderer {}

extension ARSessionManager: @preconcurrency ARSessionDelegate {
    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) { updateSurfaces(anchors) }
    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) { updateSurfaces(anchors) }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        for anchor in anchors {
            surfaces.remove(anchor.identifier)
            planeMeshes.removeValue(forKey: anchor.identifier)
            if let guide = planeAnchors.removeValue(forKey: anchor.identifier) { arView.scene.removeAnchor(guide) }
        }
        refreshSurfaces()
    }

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        isTracking = isScanning && camera.trackingState == .normal
        if isTracking { refreshSurfaces() }
    }

    func sessionWasInterrupted(_ session: ARSession) { isTracking = false }
    func sessionShouldAttemptRelocalization(_ session: ARSession) -> Bool { true }

    func session(_ session: ARSession, didFailWithError error: Error) {
        isTracking = false
        isScanning = false
        sessionMessage = "无法继续追踪当前房间。请重新扫描。"
    }
}
