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

    init(interactor: PlacementInteractor) {
        self.interactor = interactor
    }

    func select(_ item: FurnitureItem) {
        selectedItem = item
    }

    func didPlace(_ entity: ModelEntity) {
        interactor.setSelected(entity)
        selectedEntity = entity
    }

    func rotateTo(degrees: Double) {
        rotationDeg = degrees
        interactor.rotateTo(degrees: degrees)
    }

    func scaleTo(factor: Double) {
        scaleFactor = factor
        interactor.scaleTo(factor: factor)
    }

    func removeSelected() {
        selectedEntity?.removeFromParent()
        selectedEntity = nil
        interactor.setSelected(nil)
    }
}
