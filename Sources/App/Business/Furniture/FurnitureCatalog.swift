import Foundation

/// 内置家具目录（单例），含真实世界尺寸。
@MainActor
final class FurnitureCatalog {
    static let shared = FurnitureCatalog()

    private let items: [FurnitureType: FurnitureItem]

    private init() {
        items = [
            .table: FurnitureItem(
                id: UUID(),
                type: .table,
                displayName: "桌子",
                dimensions: Dimensions(widthCm: 120, depthCm: 60, heightCm: 75)
            ),
            .chair: FurnitureItem(
                id: UUID(),
                type: .chair,
                displayName: "椅子",
                dimensions: Dimensions(widthCm: 45, depthCm: 45, heightCm: 90)
            )
        ]
    }

    func item(for type: FurnitureType) -> FurnitureItem? {
        items[type]
    }

    func allTypes() -> [FurnitureType] {
        [.table, .chair]
    }
}
