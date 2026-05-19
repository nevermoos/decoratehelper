import Foundation
import UIKit

/// APIClient 配置。mock/真实切换来自 Info.plist 的 AI_USE_MOCK。
struct APIClientConfig {
    let baseURL: URL
    let apiKey: String
    let useMock: Bool

    /// 从主 Bundle 的 Info.plist 读取配置。
    static func `default`() -> APIClientConfig {
        let info = Bundle.main.infoDictionary ?? [:]
        let useMock = (info["AI_USE_MOCK"] as? Bool) ?? true
        let base = (info["AIEndpointBaseURL"] as? String) ?? ""
        let key = (info["AIEndpointAPIKey"] as? String) ?? ""
        let url = URL(string: base.isEmpty ? "https://example.com/ai/enhance" : base)
            ?? URL(string: "https://example.com/ai/enhance")!
        return APIClientConfig(baseURL: url, apiKey: key, useMock: useMock)
    }
}

/// 网络层：封装 AI 出图请求。
/// 注意：使用 final class（非 actor），避免 UIImage（非 Sendable）跨 actor 边界的 Swift 6 并发报错。
/// 仅持有不可变的 Sendable 成员（config / session），因此声明为 Sendable，
/// 可在 @MainActor 上下文中跨 async 边界安全传递。
final class APIClient: Sendable {
    private let config: APIClientConfig
    private let session: URLSession

    var isConfigured: Bool {
        !config.useMock && config.baseURL.scheme == "https" && config.baseURL.host != "example.com"
    }

    init(config: APIClientConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    /// 上传截图并返回效果图。
    /// - useMock=true：直接返回原图（无需网络，保证流程可跑通）。
    /// - useMock=false：multipart POST 到 baseURL；失败映射为 AppError（超时/离线/网络/解码）。
    func enhance(_ image: UIImage) async throws -> UIImage {
        if config.useMock {
            return image
        }

        guard isConfigured else { throw AppError.unknown }
        var request = URLRequest(url: config.baseURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        if !config.apiKey.isEmpty {
            request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            throw AppError.unknown
        }
        request.httpBody = Self.multipartBody(boundary: boundary, jpeg: jpeg, style: "realistic")

        do {
            let (data, response) = try await session.data(for: request)
            guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
                throw AppError.network(URLError(.badServerResponse))
            }
            let resp = try JSONDecoder().decode(AIEnhanceResponse.self, from: data)
            guard resp.code == 0, let imgData = Data(base64Encoded: resp.data), let img = UIImage(data: imgData) else {
                throw AppError.decode(NSError(domain: "AIEnhance", code: resp.code, userInfo: [NSLocalizedDescriptionKey: resp.message]))
            }
            return img
        } catch let err as AppError {
            throw err
        } catch let urlErr as URLError {
            switch urlErr.code {
            case .timedOut:
                throw AppError.timeout
            case .notConnectedToInternet, .cannotConnectToHost, .networkConnectionLost:
                throw AppError.offline
            default:
                throw AppError.network(urlErr)
            }
        } catch {
            throw AppError.unknown
        }
    }

    private static func multipartBody(boundary: String, jpeg: Data, style: String) -> Data {
        var body = Data()
        let crlf = "\r\n"
        body.append("--\(boundary)\(crlf)".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"style\"\(crlf)\(crlf)".data(using: .utf8)!)
        body.append("\(style)\(crlf)".data(using: .utf8)!)
        body.append("--\(boundary)\(crlf)".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"capture.jpg\"\(crlf)".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\(crlf)\(crlf)".data(using: .utf8)!)
        body.append(jpeg)
        body.append("\(crlf)--\(boundary)--\(crlf)".data(using: .utf8)!)
        return body
    }
}
