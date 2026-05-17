import Intents

/// Intents 扩展入口：处理放置家具 / 拍照预览两类意图。
/// P0 骨架：返回 success/ready；跨进程驱动 App 列入 P1（需 App Group）。
class IntentHandler: INExtension, PlaceFurnitureIntentHandling, CapturePreviewIntentHandling {
    override func handler(for intent: INIntent) -> Any {
        return self
    }

    func handle(intent: PlaceFurnitureIntent, completion: @escaping (PlaceFurnitureIntentResponse) -> Void) {
        completion(PlaceFurnitureIntentResponse(code: .success, userActivity: nil))
    }

    func confirm(intent: PlaceFurnitureIntent, completion: @escaping (PlaceFurnitureIntentResponse) -> Void) {
        completion(PlaceFurnitureIntentResponse(code: .ready, userActivity: nil))
    }

    func handle(intent: CapturePreviewIntent, completion: @escaping (CapturePreviewIntentResponse) -> Void) {
        completion(CapturePreviewIntentResponse(code: .success, userActivity: nil))
    }

    func confirm(intent: CapturePreviewIntent, completion: @escaping (CapturePreviewIntentResponse) -> Void) {
        completion(CapturePreviewIntentResponse(code: .ready, userActivity: nil))
    }
}
