import Foundation
import Intents

// MARK: - Response

/// 放置家具意图的响应。
/// 纯代码模式下 Xcode 不会生成 *IntentResponse 子类，
/// 因此这里手动定义，使其具备 code 与 userActivity（与 .intentdefinition 生成的子类等价）。
@objc public enum PlaceFurnitureIntentResponseCode: Int {
    case unspecified = 0
    case ready = 1
    case success = 2
    case failure = 3
    case inProgress = 4
    case confirm = 5
}

@objc(PlaceFurnitureIntentResponse)
public final class PlaceFurnitureIntentResponse: INIntentResponse {
    @objc public private(set) var code: PlaceFurnitureIntentResponseCode

    @objc(initWithCode:userActivity:)
    public init(code: PlaceFurnitureIntentResponseCode, userActivity: NSUserActivity?) {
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
        self.code = PlaceFurnitureIntentResponseCode(rawValue: raw) ?? .unspecified
        super.init(coder: aDecoder)
    }

    public override func encode(with aCoder: NSCoder) {
        super.encode(with: aCoder)
        aCoder.encode(code.rawValue, forKey: "code")
    }
}

// MARK: - Intent

/// 放置家具意图（纯代码定义，无需 .intentdefinition）。
/// 该文件同时编入 App 与 Intents 两个 target。
public final class PlaceFurnitureIntent: INIntent {
    /// 家具类型原始值：table / chair / unknown
    @objc dynamic var furnitureType: String?
}

// MARK: - Handling Protocol

/// 与系统自定义意图处理协议同构，但显式指定 Obj-C selector，
/// 使纯代码 Intent 在运行时可被 Siri 正确分发（handlePlaceFurniture:completion: 等）。
@objc public protocol PlaceFurnitureIntentHandling: AnyObject {
    @objc(handlePlaceFurniture:completion:)
    func handle(intent: PlaceFurnitureIntent, completion: @escaping (PlaceFurnitureIntentResponse) -> Void)

    @objc(confirmPlaceFurniture:completion:)
    func confirm(intent: PlaceFurnitureIntent, completion: @escaping (PlaceFurnitureIntentResponse) -> Void)
}
