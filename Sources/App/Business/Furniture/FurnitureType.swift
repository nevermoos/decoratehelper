import Foundation

/// 家具类型。unknown 用于 Codable 兜底。
enum FurnitureType: String, CaseIterable, Codable, Identifiable {
    case table = "table"
    case chair = "chair"
    case unknown = "unknown"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .table: return "桌子"
        case .chair: return "椅子"
        case .unknown: return "未知"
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
