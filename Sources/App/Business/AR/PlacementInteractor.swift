import Foundation
import RealityKit

/// 放置交互：为选中的家具实体安装拖拽/旋转/缩放手势，并提供程序化旋转/缩放。
@MainActor
final class PlacementInteractor {
    private weak var arView: ARView?
    var selected: ModelEntity?

    init(arView: ARView) {
        self.arView = arView
    }

    /// 安装 RealityKit 内置拖拽手势，使已放置家具可被拖动移动。
    /// （旋转/缩放仍由属性面板的滑块控制，避免与手势冲突。）
    func attachGestures(to entity: ModelEntity) {
        _ = arView?.installGestures([.translation], for: entity)
        selected = entity
    }

    func setSelected(_ entity: ModelEntity?) {
        selected = entity
    }

    /// 按绝对角度（度）旋转选中家具。
    func rotateTo(degrees: Double) {
        guard let selected else { return }
        let radians = Float(degrees) * .pi / 180
        selected.transform.rotation = simd_quatf(angle: radians, axis: SIMD3<Float>(0, 1, 0))
    }

    /// 按绝对缩放因子缩放选中家具。
    func scaleTo(factor: Double) {
        guard let selected else { return }
        let f = Float(min(3.0, max(0.2, factor)))
        selected.transform.scale = SIMD3<Float>(repeating: f)
    }
}
