import Foundation

/// AI 出图上传请求（占位契约，真实接口可在此基础上扩展）。
struct AIEnhanceRequest: Codable {
    /// 风格提示，例如 "realistic interior"。
    var style: String
    /// 截图 base64（PNG/JPEG）。
    var imageBase64: String

    init(style: String = "realistic", imageBase64: String) {
        self.style = style
        self.imageBase64 = imageBase64
    }
}
