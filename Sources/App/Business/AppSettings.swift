import Foundation

/// 全局用户设置（轻量、持久化到 UserDefaults）。
///
/// 目前承载：引导页是否已看过。
@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()

    /// 引导页是否已完整看过（用于首启动自动展示引导页）。
    var hasSeenGuide: Bool {
        didSet { UserDefaults.standard.set(hasSeenGuide, forKey: "guide.seen") }
    }

    private init() {
        hasSeenGuide = UserDefaults.standard.bool(forKey: "guide.seen")
    }
}
