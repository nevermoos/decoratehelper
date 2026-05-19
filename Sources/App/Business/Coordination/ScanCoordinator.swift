import Foundation
import RealityKit
import ARKit
import UIKit

/// 协调器：连接扫描页 UI（SwiftUI）与 AR 渲染层 / 家具状态层 / 拍照服务。
///
/// 持有单一 `FurnitureStore` 作为数据源，并把 `ARSessionManager` 注册为其渲染器；
/// 选中态变化时驱动渲染层显示 / 隐藏选择框。
@MainActor
final class ScanCoordinator {
    let ar: ARSessionManager
    let store: FurnitureStore
    let placement: PlacementViewModel
    let panel: FurniturePanelViewModel

    init(store: FurnitureStore, placement: PlacementViewModel, panel: FurniturePanelViewModel) {
        self.ar = ARSessionManager()
        self.store = store
        self.placement = placement
        self.panel = panel
        store.renderer = ar
        placement.onShowSelectionBox = { [weak ar] entity in ar?.showSelectionBox(for: entity) }
        placement.onHideSelectionBox = { [weak ar] in ar?.hideSelectionBox() }
    }

    func selectPlaced(_ entity: ModelEntity) {
        placement.selectEntity(entity)
    }

    func placeSelected(at worldTransform: matrix_float4x4) {
        guard let entity = store.placeActive(at: worldTransform) else { return }
        placement.didPlace(entity)
    }
}
