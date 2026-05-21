import Foundation
import simd

/// 窗户多边形状态。
public enum PolygonState: Sendable, Equatable {
    case drawing   // 绘制中（顶点不足 4 或尚未确认）
    case confirmed // 已确认（4 顶点）
}

/// 窗户多边形值类型：墙面上的窗角顶点（ARKit 世界系，米）。
///
/// 窗户为四边形，固定由 **4 个顶点** 定义（非三角形）。
/// 通过 `add` / `undo` / `reset` / `confirm` 维护绘制状态机。
/// 顶点顺序即绘制顺序，投影与面积计算均按此顺序处理。
public struct WindowPolygon: Sendable, Equatable {
    /// 窗户固定顶点数。
    public static let requiredVertexCount: Int = 4

    public private(set) var vertices: [SIMD3<Float>]
    public private(set) var wallAnchorID: String
    public private(set) var state: PolygonState
    private var roomReference: SIMD3<Float>?

    public init(vertices: [SIMD3<Float>] = [], wallAnchorID: String = "", roomReference: SIMD3<Float>? = nil) {
        self.vertices = vertices
        self.wallAnchorID = wallAnchorID
        self.roomReference = roomReference
        self.state = .drawing
        confirm()
    }

    /// The user taps around the perimeter. Reject repeated, crossed and non-coplanar corners.
    public var canConfirm: Bool {
        guard vertices.count == Self.requiredVertexCount, let normal = wallNormal else { return false }
        return vertices.indices.allSatisfy { index in
            let a = vertices[index]
            let b = vertices[(index + 1) % vertices.count]
            let c = vertices[(index + 2) % vertices.count]
            let turn = simd_dot(simd_cross(b - a, c - b), normal)
            let planeDistance = abs(simd_dot(a - vertices[0], normal))
            return turn > 0.0001 && planeDistance < 0.04
        }
    }

    var insideNormal: SIMD3<Float>? {
        guard let roomReference, let normal = wallNormal else { return nil }
        let side = simd_dot(roomReference - vertices[0], normal)
        guard abs(side) > 0.001 else { return nil }
        return side > 0 ? normal : -normal
    }

    private var wallNormal: SIMD3<Float>? {
        guard vertices.count >= 3 else { return nil }
        let cross = simd_cross(vertices[1] - vertices[0], vertices[2] - vertices[0])
        let area = simd_length(cross)
        guard area.isFinite, area > 0.0001 else { return nil }
        return cross / area
    }

    /// Keep all corners on the wall selected by the first tap.
    public mutating func add(_ point: SIMD3<Float>, wallID: String = "", cameraPosition: SIMD3<Float>? = nil) {
        guard state == .drawing, vertices.count < Self.requiredVertexCount,
              wallAnchorID.isEmpty || wallAnchorID == wallID,
              vertices.allSatisfy({ simd_distance($0, point) >= 0.01 }) else { return }
        if vertices.isEmpty {
            wallAnchorID = wallID
            roomReference = cameraPosition
        }
        vertices.append(point)
    }

    /// 撤销最后一个顶点。
    public mutating func undo() {
        guard !vertices.isEmpty else { return }
        vertices.removeLast()
        state = .drawing
        if vertices.isEmpty { reset() }
    }

    /// 清空全部顶点，回到 `drawing`。
    public mutating func reset() {
        vertices.removeAll()
        wallAnchorID = ""
        roomReference = nil
        state = .drawing
    }

    /// 确认多边形。要求恰好 4 顶点，否则返回 false 且不改变状态。
    @discardableResult
    public mutating func confirm() -> Bool {
        guard canConfirm else { return false }
        state = .confirmed
        return true
    }
}
