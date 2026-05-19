import Foundation

/// 家具类型。unknown 用于 Codable 兜底。
enum FurnitureType: String, CaseIterable, Codable, Identifiable, Sendable {
    case table = "table"
    case chair = "chair"
    case sofa = "sofa"
    case bed = "bed"
    case wardrobe = "wardrobe"
    case cabinet = "cabinet"
    case tvStand = "tvStand"
    case coffeeTable = "coffeeTable"
    case nightstand = "nightstand"
    case floorLamp = "floorLamp"
    case plant = "plant"
    case rug = "rug"
    case unknown = "unknown"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .table: return "餐桌"
        case .chair: return "椅子"
        case .sofa: return "沙发"
        case .bed: return "床"
        case .wardrobe: return "衣柜"
        case .cabinet: return "边柜"
        case .tvStand: return "电视柜"
        case .coffeeTable: return "茶几"
        case .nightstand: return "床头柜"
        case .floorLamp: return "落地灯"
        case .plant: return "绿植"
        case .rug: return "地毯"
        case .unknown: return "未知"
        }
    }

    /// 底部面板 / 引导页使用的 SF Symbols 图标。
    var icon: String {
        switch self {
        case .table: return "table.furniture"
        case .chair: return "chair"
        case .sofa: return "sofa"
        case .bed: return "bed.double"
        case .wardrobe: return "cabinet"
        case .cabinet: return "archivebox"
        case .tvStand: return "tv"
        case .coffeeTable: return "table.furniture"
        case .nightstand: return "tray"
        case .floorLamp: return "lamp.floor"
        case .plant: return "leaf"
        case .rug: return "square.fill"
        case .unknown: return "questionmark"
        }
    }

    /// 是否为小件家具（用于面板分组/默认排序）。
    var isSmall: Bool {
        switch self {
        case .coffeeTable, .nightstand, .floorLamp, .plant, .rug: return true
        default: return false
        }
    }

    /// Codable：未知值回退到 unknown，避免解码失败。
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        self = FurnitureType(rawValue: s) ?? .unknown
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}
