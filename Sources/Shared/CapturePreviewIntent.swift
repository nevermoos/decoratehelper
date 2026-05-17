import Foundation
import Intents

// MARK: - Response

/// 拍照预览意图的响应（无参数意图的等价响应子类）。
@objc public enum CapturePreviewIntentResponseCode: Int {
    case unspecified = 0
    case ready = 1
    case success = 2
    case failure = 3
    case inProgress = 4
    case confirm = 5
}

@objc(CapturePreviewIntentResponse)
public final class CapturePreviewIntentResponse: INIntentResponse {
    @objc public private(set) var code: CapturePreviewIntentResponseCode

    @objc(initWithCode:userActivity:)
    public init(code: CapturePreviewIntentResponseCode, userActivity: NSUserActivity?) {
        self.code = code
        super.init()
        self.userActivity = userActivity
    }

    override init() {
        self.code = .unspecified
        super.init()
    }

    public required init?(coder aDecoder: NSCoder) {
        let raw = aDecoder.decodeInteger(forKey: "code")
        self.code = CapturePreviewIntentResponseCode(rawValue: raw) ?? .unspecified
        super.init(coder: aDecoder)
    }

    public override func encode(with aCoder: NSCoder) {
        super.encode(with: aCoder)
        aCoder.encode(code.rawValue, forKey: "code")
    }
}

// MARK: - Intent

/// 拍照预览意图（无参数）。
/// 该文件同时编入 App 与 Intents 两个 target。
public final class CapturePreviewIntent: INIntent {}

// MARK: - Handling Protocol

@objc public protocol CapturePreviewIntentHandling: AnyObject {
    @objc(handleCapturePreview:completion:)
    func handle(intent: CapturePreviewIntent, completion: @escaping (CapturePreviewIntentResponse) -> Void)

    @objc(confirmCapturePreview:completion:)
    func confirm(intent: CapturePreviewIntent, completion: @escaping (CapturePreviewIntentResponse) -> Void)
}
