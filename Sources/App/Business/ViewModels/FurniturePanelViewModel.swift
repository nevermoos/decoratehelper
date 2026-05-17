import Foundation

/// 家具选择面板状态。
@MainActor
@Observable
final class FurniturePanelViewModel {
    private let catalog: FurnitureCatalog
    var selectedType: FurnitureType?

    init(catalog: FurnitureCatalog = .shared) {
        self.catalog = catalog
    }

    var types: [FurnitureType] { catalog.allTypes() }

    @discardableResult
    func select(_ type: FurnitureType) -> FurnitureItem? {
        selectedType = type
        return catalog.item(for: type)
    }
}
