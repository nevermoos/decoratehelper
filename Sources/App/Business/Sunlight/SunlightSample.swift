import simd

enum SunlightSample {
    static let location = GeoLocation(latitude: 22.5431, longitude: 114.0579, timeZone: .init(identifier: "Asia/Shanghai")!)
    static let floor = Plane3D(point: .zero, normal: SIMD3<Float>(0, 1, 0))
    static let initialQuery = SolarQuery(year: 2026, dayOfYear: 355, hour: 11, minute: 30)

    // South-facing opening on the z = 0 wall. The room lies toward -Z.
    static let window = WindowPolygon(
        vertices: [SIMD3<Float>(-0.9, 0.9, 0), SIMD3<Float>(0.9, 0.9, 0),
                   SIMD3<Float>(0.9, 2.2, 0), SIMD3<Float>(-0.9, 2.2, 0)],
        roomReference: SIMD3<Float>(0, 1, -2)
    )
}
