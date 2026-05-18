import Foundation
import Intents

/// App 侧 Siri 意图处理：donate 意图 + 在 App 内处理由 Shortcuts/Siri 唤起并继续到 App 的意图。
///
/// 原 decorateHelperIntents 扩展（仅骨架，返回 success/ready）已并入本类：
/// 当 App 通过 `.onContinueUserActivity` 收到意图时，这里把意图分发到真实的业务闭包
/// （onPlace / onCapture），由 ScanView 在 onAppear 接入。
/// 跨进程（Siri 直接唤醒 App）驱动列入 P1（需 App Group）。
@MainActor
final class IntentHandling {
    static let shared = IntentHandling()

    /// 与 Intent 类名一致，用于 NSUserActivityTypes 与 .onContinueUserActivity 匹配。
    static let placeActivityType = "PlaceFurnitureIntent"
    static let captureActivityType = "CapturePreviewIntent"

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

    /// App 内处理由 Shortcuts/Siri 唤起并继续到 App 的意图（取代了原 Intents 扩展的角色）。
    func handle(_ activity: NSUserActivity) {
        guard let intent = activity.interaction?.intent else { return }
        if let place = intent as? PlaceFurnitureIntent,
           let raw = place.furnitureType,
           let type = FurnitureType(rawValue: raw) {
            onPlace?(type)
        } else if intent is CapturePreviewIntent {
            onCapture?()
        }
    }
}
