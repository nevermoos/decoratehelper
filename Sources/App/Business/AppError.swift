import Foundation

/// 跨层统一错误类型。UI 层据此展示兜底文案。
enum AppError: Error {
    case network(Error)
    case timeout
    case offline
    case decode(Error)
    case captureFailed
    case unknown
}
