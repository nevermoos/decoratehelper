import Foundation
import Intents

/// App 侧 Siri 意图处理：donate 意图 + 暴露供 UI 接线的闭包。
/// 跨进程（Siri -> App）驱动列入 P1（需 App Group）；P0 仅完成 donate 与骨架。
@MainActor
final class IntentHandling {
    static let shared = IntentHandling()

    /// 由 ScanView 在 onAppear 接入：放置指定类型家具。
    var onPlace: ((FurnitureType) -> Void)?
    /// 由 ScanView 在 onAppear 接入：执行截图/生成。
    var onCapture: (() -> Void)?

    private init() {}

    func donatePlace(_ type: FurnitureType) {
        let intent = PlaceFurnitureIntent()
        intent.furnitureType = type.rawValue
        INInteraction(intent: intent, response: nil).donate(completion: nil)
    }

    func donateCapture() {
        let intent = CapturePreviewIntent()
        INInteraction(intent: intent, response: nil).donate(completion: nil)
    }
}
