import Foundation
import simd

/// 三维平面：由平面上一点 `point` 与单位法向量 `normal` 定义（ARKit 世界系，米）。
public struct Plane3D: Sendable, Equatable {
    public var point: SIMD3<Float>
    public var normal: SIMD3<Float>

    public init(point: SIMD3<Float>, normal: SIMD3<Float>) {
        self.point = point
        self.normal = normal
    }
}

/// 三维多边形：顶点集合（按序）。提供任意平面多边形的面积计算（Newell 法，单位 m²）。
public struct Polygon3D: Sendable, Equatable {
    public var vertices: [SIMD3<Float>]

    public init(vertices: [SIMD3<Float>]) {
        self.vertices = vertices
    }

    /// 多边形面积（m²）。采用 Newell 法，对任意共面多边形鲁棒。
    /// 顶点不足 3 个时返回 0。
    public func area() -> Double {
        guard vertices.count >= 3 else { return 0.0 }
        var nx: Double = 0
        var ny: Double = 0
        var nz: Double = 0
        let n = vertices.count
        for i in 0..<n {
            let current = vertices[i]
            let next = vertices[(i + 1) % n]
            nx += Double(current.y - next.y) * Double(current.z + next.z)
            ny += Double(current.z - next.z) * Double(current.x + next.x)
            nz += Double(current.x - next.x) * Double(current.y + next.y)
        }
        let length = sqrt(nx * nx + ny * ny + nz * nz)
        return length / 2.0
    }
}

/// 射线-平面求交（自由函数）。
///
/// 从 `origin` 沿单位方向 `direction` 发出射线，与 `plane` 求交。
/// 当方向与平面平行（`|dot(direction, normal)| < 1e-6`）时返回 nil。
public func rayPlaneIntersection(origin: SIMD3<Float>,
                                 direction: SIMD3<Float>,
                                 plane: Plane3D) -> SIMD3<Float>? {
    let denom = simd_dot(direction, plane.normal)
    guard abs(denom) > 1e-6 else { return nil }
    let t = simd_dot(plane.point - origin, plane.normal) / denom
    return origin + direction * t
}
