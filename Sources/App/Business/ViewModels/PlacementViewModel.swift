import Foundation
import RealityKit

/// 放置与变换状态：选中项、旋转/缩放数值。
@MainActor
@Observable
final class PlacementViewModel {
    private let interactor: PlacementInteractor

    var selectedItem: FurnitureItem?
    var selectedEntity: ModelEntity?
    var rotationDeg: Double = 0
    var scaleFactor: Double = 1

    /// 选中家具时的回调：由协调器桥接到 ARSessionManager 显示/隐藏选择框。
    var onShowSelectionBox: ((ModelEntity) -> Void)?
    var onHideSelectionBox: (() -> Void)?

    init(interactor: PlacementInteractor) {
        self.interactor = interactor
    }

    func select(_ item: FurnitureItem) {
        selectedItem = item
    }

    /// 选中已放置的家具以弹出编辑栏并显示选择框。
    /// 重复点击同一件家具为幂等操作；切换到不同家具时更新选中对象并同步其变换数值。
    func selectEntity(_ entity: ModelEntity) {
        guard selectedEntity?.id != entity.id else { return }
        selectedEntity = entity
        interactor.setSelected(entity)
        syncTransform(from: entity)
        onShowSelectionBox?(entity)
    }

    /// 完成初始放置后调用：安装拖拽手势、选中新家具并弹出编辑栏。
    func didPlace(_ entity: ModelEntity) {
        interactor.attachGestures(to: entity)
        selectEntity(entity)
    }

    /// 取消选中，隐藏编辑栏与选择框。仅清理编辑态（不改变已选家具类型）。
    func deselect() {
        selectedEntity = nil
        interactor.setSelected(nil)
        onHideSelectionBox?()
    }

    func rotateTo(degrees: Double) {
        rotationDeg = degrees
        interactor.rotateTo(degrees: degrees)
    }

    func scaleTo(factor: Double) {
        scaleFactor = factor
        interactor.scaleTo(factor: factor)
    }

    /// 将家具当前变换同步到面板滑块（最佳近似：取绕 Y 轴的偏航角与均匀缩放）。
    private func syncTransform(from entity: ModelEntity) {
        let q = entity.transform.rotation
        let yaw = atan2f(q.imag.y, q.real) * 2
        rotationDeg = Double(yaw) * 180 / .pi
        scaleFactor = Double(min(3.0, max(0.2, entity.transform.scale.x)))
    }
}
