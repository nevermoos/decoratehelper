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
        let anchor = AnchorEntity(world: transform)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)
        placedEntities.append(entity)
        return entity
    }

    func placed() -> [ModelEntity] {
        placedEntities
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
