import Foundation
import UIKit

/// 内置家具目录（单例），集中维护「可摆放家具」的真实尺寸、配色与图标。
///
/// 尺寸全部以真实世界厘米表达，建模时由 `FurnitureItem.buildEntity()` 统一换算为米。
@MainActor
final class FurnitureCatalog {
    static let shared = FurnitureCatalog()

    private let items: [FurnitureType: FurnitureItem]

    private init() {
        items = [
            .table: FurnitureItem(type: .table, displayName: "餐桌", icon: FurnitureType.table.icon,
                                  color: UIColor(red: 0.55, green: 0.38, blue: 0.24, alpha: 1),
                                  dimensions: .init(widthCm: 120, depthCm: 60, heightCm: 75)),
            .chair: FurnitureItem(type: .chair, displayName: "椅子", icon: FurnitureType.chair.icon,
                                  color: UIColor(red: 0.72, green: 0.55, blue: 0.36, alpha: 1),
                                  dimensions: .init(widthCm: 45, depthCm: 45, heightCm: 90)),
            .sofa: FurnitureItem(type: .sofa, displayName: "沙发", icon: FurnitureType.sofa.icon,
                                 color: UIColor(red: 0.42, green: 0.52, blue: 0.62, alpha: 1),
                                 dimensions: .init(widthCm: 200, depthCm: 90, heightCm: 85)),
            .bed: FurnitureItem(type: .bed, displayName: "床 1.5m", icon: FurnitureType.bed.icon,
                                color: UIColor(red: 0.86, green: 0.81, blue: 0.70, alpha: 1),
                                dimensions: .init(widthCm: 150, depthCm: 200, heightCm: 55)),
            .wardrobe: FurnitureItem(type: .wardrobe, displayName: "衣柜", icon: FurnitureType.wardrobe.icon,
                                     color: UIColor(red: 0.72, green: 0.55, blue: 0.36, alpha: 1),
                                     dimensions: .init(widthCm: 120, depthCm: 60, heightCm: 200)),
            .cabinet: FurnitureItem(type: .cabinet, displayName: "边柜", icon: FurnitureType.cabinet.icon,
                                    color: UIColor(red: 0.62, green: 0.64, blue: 0.68, alpha: 1),
                                    dimensions: .init(widthCm: 120, depthCm: 45, heightCm: 80)),
            .tvStand: FurnitureItem(type: .tvStand, displayName: "电视柜", icon: FurnitureType.tvStand.icon,
                                    color: UIColor(red: 0.32, green: 0.33, blue: 0.36, alpha: 1),
                                    dimensions: .init(widthCm: 160, depthCm: 40, heightCm: 50)),
            .coffeeTable: FurnitureItem(type: .coffeeTable, displayName: "茶几", icon: FurnitureType.coffeeTable.icon,
                                        color: UIColor(red: 0.55, green: 0.38, blue: 0.24, alpha: 1),
                                        dimensions: .init(widthCm: 100, depthCm: 50, heightCm: 45)),
            .nightstand: FurnitureItem(type: .nightstand, displayName: "床头柜", icon: FurnitureType.nightstand.icon,
                                       color: UIColor(red: 0.72, green: 0.55, blue: 0.36, alpha: 1),
                                       dimensions: .init(widthCm: 40, depthCm: 40, heightCm: 50)),
            .floorLamp: FurnitureItem(type: .floorLamp, displayName: "落地灯", icon: FurnitureType.floorLamp.icon,
                                      color: UIColor(red: 0.20, green: 0.20, blue: 0.22, alpha: 1),
                                      dimensions: .init(widthCm: 30, depthCm: 30, heightCm: 160)),
            .plant: FurnitureItem(type: .plant, displayName: "绿植", icon: FurnitureType.plant.icon,
                                  color: UIColor(red: 0.33, green: 0.55, blue: 0.32, alpha: 1),
                                  dimensions: .init(widthCm: 35, depthCm: 35, heightCm: 120)),
            .rug: FurnitureItem(type: .rug, displayName: "地毯", icon: FurnitureType.rug.icon,
                                color: UIColor(red: 0.55, green: 0.68, blue: 0.82, alpha: 1),
                                dimensions: .init(widthCm: 160, depthCm: 230, heightCm: 2)),
        ]
    }

    /// 全部可选家具（按推荐顺序：大件在前，小件在后）。
    var allItems: [FurnitureItem] {
        [.table, .chair, .sofa, .bed, .wardrobe, .cabinet, .tvStand,
         .coffeeTable, .nightstand, .floorLamp, .plant, .rug]
            .compactMap { items[$0] }
    }

    func item(for type: FurnitureType) -> FurnitureItem? { items[type] }

    func allTypes() -> [FurnitureType] { Array(items.keys) }
}
