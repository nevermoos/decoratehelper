import RealityKit
import simd

/// Both layers use the same room coordinates as the furniture anchors.
/// Capture can hide the construction guides while retaining the actual floor projection.
@MainActor
final class SunlightScene {
    private let guides = AnchorEntity(world: matrix_identity_float4x4)
    private let footprint = AnchorEntity(world: matrix_identity_float4x4)
    private let compass: FloorCompassRenderer
    private let window: WindowRenderer
    private let highlight: FloorHighlightRenderer
    private let sun: SunRenderer
    private let rays: SunRayRenderer

    init(arView: ARView) {
        arView.scene.addAnchor(guides)
        arView.scene.addAnchor(footprint)
        compass = FloorCompassRenderer(anchor: guides)
        window = WindowRenderer(anchor: guides)
        highlight = FloorHighlightRenderer(anchor: footprint)
        sun = SunRenderer(anchor: guides)
        rays = SunRayRenderer(anchor: guides)
    }

    func setVisibility(showGuides: Bool, showProjection: Bool) {
        guides.isEnabled = showGuides
        footprint.isEnabled = showProjection
    }

    func updateFloor(_ floor: Plane3D?) {
        if let floor { compass.show(on: floor) }
        else { compass.hide() }
    }

    func updateWindow(_ polygon: WindowPolygon) {
        window.reset()
        if polygon.state == .drawing {
            for vertex in polygon.vertices { window.addFocusMarker(at: vertex) }
        }
        if polygon.canConfirm { window.renderWindow(vertices: polygon.vertices) }
    }

    func updateResult(_ result: SunlightResult?, corners: [SIMD3<Float>]) {
        highlight.update(result?.projectedPolygon)
        if let sunPoint = result?.sunPoint { sun.show(at: sunPoint) }
        else { sun.hide() }
        rays.update(sunPoint: result?.sunPoint, corners: corners, groundPoints: result?.projectedPolygon)
    }

    func detach(from arView: ARView) {
        arView.scene.removeAnchor(guides)
        arView.scene.removeAnchor(footprint)
    }
}
