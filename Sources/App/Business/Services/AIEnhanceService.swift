import Foundation
import RealityKit
import UIKit

/// AI 出图编排：截图 -> 调用网络层 -> 返回效果图（失败/离线时兜底返回原截图）。
@MainActor
@Observable
final class AIEnhanceService {
    struct EnhanceResult {
        let image: UIImage
        let isFallback: Bool
        let error: AppError?
    }

    private let client: APIClient
    private let capturer: CaptureService

    init(client: APIClient, capturer: CaptureService) {
        self.client = client
        self.capturer = capturer
    }

    func enhancePreview(from arView: ARView) async -> EnhanceResult {
        guard let shot = await capturer.capture(arView) else {
            return EnhanceResult(image: UIImage(), isFallback: true, error: .unknown)
        }
        do {
            let image = try await client.enhance(shot)
            return EnhanceResult(image: image, isFallback: false, error: nil)
        } catch {
            let appError: AppError = (error as? AppError) ?? .unknown
            // 离线/失败兜底：返回原始截图，保证流程可完成。
            return EnhanceResult(image: shot, isFallback: true, error: appError)
        }
    }
}
