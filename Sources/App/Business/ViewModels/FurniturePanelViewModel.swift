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

    /// 面板直接展示的家具（含图标 / 配色），按推荐顺序排列。
    var allItems: [FurnitureItem] { catalog.allItems }

    @discardableResult
    func select(_ type: FurnitureType) -> FurnitureItem? {
        selectedType = type
        return catalog.item(for: type)
    }
}
