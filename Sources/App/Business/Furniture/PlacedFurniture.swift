import Foundation
import RealityKit

/// 单件「已放置家具」的可序列化变换。
///
/// 仅追踪位置 / 绕 Y 轴偏航角 / 等比缩放——这三项足以覆盖 UI 提供的所有调节维度，
/// 且能与 RealityKit 实体的世界变换互相转换。移动由 RealityKit 拖拽手势在渲染层完成，
/// 这里只保留放置时的初始位置，旋转/缩放通过 `updateFurniture` 下发时保留当前位置。
struct FurnitureTransform {
    var position: SIMD3<Float> = .zero
    var yawRadians: Float = 0
    var scale: Float = 1

    /// 转成 RealityKit 实体变换（绕 Y 轴旋转 + 等比缩放 + 平移）。
    func toTransform() -> Transform {
        let c = cos(yawRadians)
        let s = sin(yawRadians)
        let rotation = simd_quatf(ix: 0, iy: s, iz: 0, r: c)
        return Transform(scale: SIMD3<Float>(repeating: scale),
                         rotation: rotation,
                         translation: position)
    }
}

/// 场景中的一件家具：唯一实例 ID + 类型 + 元数据 + 当前变换。
///
/// 这是「家具操作」的唯一真相源（single source of truth）。
/// AR 渲染层（`ARSessionManager`）只负责把它同步到 3D 场景，不再各自维护一份家具列表。
struct PlacedFurniture: Identifiable {
    let id: UUID
    let type: FurnitureType
    let item: FurnitureItem
    var transform: FurnitureTransform

    init(id: UUID = UUID(), type: FurnitureType, item: FurnitureItem, transform: FurnitureTransform) {
        self.id = id
        self.type = type
        self.item = item
        self.transform = transform
    }
}

extension matrix_float4x4 {
    /// 提取平移分量。
    var translation: SIMD3<Float> {
        SIMD3<Float>(columns.3.x, columns.3.y, columns.3.z)
    }
}
