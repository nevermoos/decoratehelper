import Foundation
import RealityKit

/// 场景渲染协议：把「家具状态（FurnitureStore）」与「具体 AR 渲染（ARSessionManager）」解耦。
///
/// 状态层只描述「有哪些家具、各自变换如何」；渲染层负责把状态同步到 RealityKit 场景。
/// 这样家具的增删改查全部收敛到 FurnitureStore，AR 层只做单向渲染，避免双份状态互相漂移。
@MainActor
protocol FurnitureSceneRenderer: AnyObject {
    /// 新增一件家具并返回其根实体。
    @discardableResult
    func addFurniture(_ item: PlacedFurniture) -> ModelEntity
    /// 现有家具的变换发生变化后同步到场景（保留被手势拖动过的位置）。
    func updateFurniture(_ item: PlacedFurniture)
    /// 按实例 ID 移除家具。
    func removeFurniture(id: UUID)
    /// 清空所有家具。
    func clearFurniture()
    /// 按实例 ID 取回根实体。
    func entity(for id: UUID) -> ModelEntity?
    /// 由任意命中实体（可能是子网格）反查其根家具的实例 ID。
    func id(for entity: ModelEntity) -> UUID?
}

/// 家具操作的唯一真相源（单一数据源）。
///
/// 统一管理：放置 / 选中 / 旋转 / 缩放 / 删除 / 清空 / 切换「活动家具类型」。
/// 移动由 RealityKit 拖拽手势在渲染层完成；旋转/缩放通过 `updateFurniture` 下发，
/// 且会保留实体的当前位置，避免把被拖动过的家具拉回初始放置点。
@MainActor
@Observable
final class FurnitureStore {
    private(set) var items: [PlacedFurniture] = []
    var selectedID: UUID?
    var activeType: FurnitureType = .table

    weak var renderer: FurnitureSceneRenderer?

    var activeItem: FurnitureItem? { FurnitureCatalog.shared.item(for: activeType) }
    var selectedItem: PlacedFurniture? { items.first { $0.id == selectedID } }
    var selectedEntity: ModelEntity? { selectedID.flatMap { renderer?.entity(for: $0) } }

    // MARK: - 选中「活动家具类型」（来自底部面板）

    /// 设置接下来点击平面时要放置的家具类型（即「切换不同家具」）。
    func setActiveType(_ type: FurnitureType) { activeType = type }

    // MARK: - 放置

    /// 在当前选中的活动家具类型下，于给定世界变换处放置一件新家具。
    /// 返回新建的根实体（供 UI 立即选中并弹出编辑栏）。
    @discardableResult
    func placeActive(at worldTransform: matrix_float4x4) -> ModelEntity? {
        guard let item = activeItem, let renderer else { return nil }
        let transform = FurnitureTransform(position: worldTransform.translation, yawRadians: 0, scale: 1)
        let placed = PlacedFurniture(type: item.type, item: item, transform: transform)
        items.append(placed)
        let entity = renderer.addFurniture(placed)
        selectedID = placed.id
        return entity
    }

    // MARK: - 选中

    func select(id: UUID) { selectedID = id }
    func deselect() { selectedID = nil }

    // MARK: - 旋转 / 缩放

    func setSelectedRotation(degrees: Double) {
        guard let id = selectedID, let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].transform.yawRadians = Float(degrees) * .pi / 180
        renderer?.updateFurniture(items[idx])
    }

    func setSelectedScale(_ factor: Double) {
        guard let id = selectedID, let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].transform.scale = Float(factor)
        renderer?.updateFurniture(items[idx])
    }

    func moveSelected(to position: SIMD3<Float>) {
        guard let index = items.firstIndex(where: { $0.id == selectedID }) else { return }
        items[index].transform.position = position
        renderer?.updateFurniture(items[index])
    }

    // MARK: - 删除 / 清空

    func deleteSelected() {
        guard let id = selectedID else { return }
        items.removeAll { $0.id == id }
        renderer?.removeFurniture(id: id)
        selectedID = nil
    }

    func clearAll() {
        items.removeAll()
        renderer?.clearFurniture()
        selectedID = nil
    }
}
