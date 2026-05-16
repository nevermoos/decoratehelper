import Foundation
import RealityKit
import UIKit

/// 一件家具的数据模型 + 运行时程序化生成 ModelEntity。
struct FurnitureItem: Identifiable {
    let id: UUID
    let type: FurnitureType
    let displayName: String
    let dimensions: Dimensions

    /// 运行时用基础几何体组合出真实尺寸的家具模型（零外部 USDZ 资源）。
    /// 生成的实体原点位于家具底部中心，便于放置到检测到的平面。
    @MainActor
    func buildEntity() -> ModelEntity {
        let m = dimensions.sizeInMeters()
        let material = SimpleMaterial(color: UIColor(white: 0.55, alpha: 1.0), roughness: 0.7, isMetallic: false)
        let root = ModelEntity()

        switch type {
        case .table, .unknown:
            buildTable(into: root, w: m.x, d: m.z, h: m.y, material: material)
        case .chair:
            buildChair(into: root, w: m.x, d: m.z, h: m.y, material: material)
        }
        return root
    }

    @MainActor
    private func buildTable(into root: ModelEntity, w: Float, d: Float, h: Float, material: SimpleMaterial) {
        let topThickness: Float = 0.04
        let legH = max(0.05, h - topThickness)
        let r: Float = 0.025

        let top = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(w, topThickness, d)), materials: [material])
        top.position = SIMD3<Float>(0, legH + topThickness / 2, 0)
        root.addChild(top)

        let xOff = w / 2 - r
        let zOff = d / 2 - r
        for sx in [-1, 1] {
            for sz in [-1, 1] {
                // 注：MeshResource.generateCylinder 在 iOS 18+ 才可用，P0 以方柱近似桌腿以保证 iOS 17 兼容。
                let leg = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(2 * r, legH, 2 * r)), materials: [material])
                leg.position = SIMD3<Float>(Float(sx) * xOff, legH / 2, Float(sz) * zOff)
                root.addChild(leg)
            }
        }
    }

    @MainActor
    private func buildChair(into root: ModelEntity, w: Float, d: Float, h: Float, material: SimpleMaterial) {
        let seatThickness: Float = 0.05
        let legH = max(0.05, h - seatThickness)
        let r: Float = 0.022
        let backH: Float = min(0.5, h * 0.5)

        let seat = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(w, seatThickness, d)), materials: [material])
        seat.position = SIMD3<Float>(0, legH + seatThickness / 2, 0)
        root.addChild(seat)

        let back = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(w, backH, 0.05)), materials: [material])
        back.position = SIMD3<Float>(0, legH + seatThickness + backH / 2, -(d / 2 - 0.025))
        root.addChild(back)

        let xOff = w / 2 - r
        let zOff = d / 2 - r
        for sx in [-1, 1] {
            for sz in [-1, 1] {
                let leg = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(2 * r, legH, 2 * r)), materials: [material])
                leg.position = SIMD3<Float>(Float(sx) * xOff, legH / 2, Float(sz) * zOff)
                root.addChild(leg)
            }
        }
    }
}
