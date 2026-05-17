import Foundation

/// AI 出图返回（占位契约）。
/// 约定：code == 0 表示成功；data 为 base64 编码的 PNG 图片。
struct AIEnhanceResponse: Codable {
    var code: Int
    var message: String
    /// base64 编码的 PNG 图片数据。
    var data: String

    init(code: Int = 0, message: String = "ok", data: String = "") {
        self.code = code
        self.message = message
        self.data = data
    }
}
