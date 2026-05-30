import Foundation
import RealityKit

/// 放置交互的视图模型：在 FurnitureStore（唯一真相源）之上为 UI 提供选中态与变换调节。
///
/// UI 只与 PlacementViewModel 打交道：选中家具类型、选中场景中的家具、旋转/缩放、取消选中。
/// 所有状态变更最终落到 FurnitureStore 并下发到渲染层（ARSessionManager）。
@MainActor
@Observable
final class PlacementViewModel {
    private let store: FurnitureStore

    /// 当前选中并准备放置的家具（来自底部面板）。
    var selectedItem: FurnitureItem?
    var rotationDeg: Double = 0
    var scaleFactor: Double = 1

    /// 选中框显示/隐藏回调（由协调器桥接到 ARSessionManager）。
    var onShowSelectionBox: ((ModelEntity) -> Void)?
    var onHideSelectionBox: (() -> Void)?

    init(store: FurnitureStore) {
        self.store = store
    }

    /// 当前选中的已放置家具实体（用于属性面板显隐与删除）。
    var selectedEntity: ModelEntity? { store.selectedEntity }

    /// 已放置家具列表（用于决定是否显示拍照按钮）。
    var items: [PlacedFurniture] { store.items }

    /// 当前是否有选中的已放置家具。
    var hasSelection: Bool { store.selectedItem != nil }
    var placedItem: FurnitureItem? { store.selectedItem?.item }

    /// 从底部面板选择一种家具，作为接下来点击平面放置的「活动家具」（即切换不同家具类型）。
    func select(_ item: FurnitureItem) {
        selectedItem = item
        store.setActiveType(item.type)
    }

    /// 选中场景中已放置的家具（由射线命中驱动）。重复点击同一件为幂等。
    func selectEntity(_ entity: ModelEntity) {
        guard selectedEntity?.id != entity.id else { return }
        guard let id = store.renderer?.id(for: entity) else { return }
        store.select(id: id)
        syncTransform()
        if let e = selectedEntity { onShowSelectionBox?(e) }
    }

    /// 家具刚被放置后调用：同步选择框与滑杆数值。
    func didPlace(_ entity: ModelEntity) {
        syncTransform()
        onShowSelectionBox?(entity)
    }

    /// 取消选中，隐藏编辑栏与选择框。仅清理编辑态（不改变已选家具类型）。
    func deselect() {
        store.deselect()
        onHideSelectionBox?()
    }

    func clearPendingItem() { selectedItem = nil }

    /// 整体复位（清除选中家具类型与变换滑杆）。
    func reset() {
        store.deselect()
        selectedItem = nil
        rotationDeg = 0
        scaleFactor = 1
        onHideSelectionBox?()
    }

    func rotateTo(degrees: Double) {
        rotationDeg = degrees
        store.setSelectedRotation(degrees: degrees)
    }

    func scaleTo(factor: Double) {
        let clamped = min(max(factor, 0.1), 3.0)
        scaleFactor = clamped
        store.setSelectedScale(clamped)
    }

    /// 将家具当前变换同步到面板滑块（取绕 Y 轴的偏航角与均匀缩放）。
    private func syncTransform() {
        guard let placed = store.selectedItem else { return }
        rotationDeg = Double(placed.transform.yawRadians) * 180 / .pi
        scaleFactor = Double(placed.transform.scale)
    }
}
