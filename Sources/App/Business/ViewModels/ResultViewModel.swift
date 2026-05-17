import Foundation
import RealityKit
import UIKit
import Photos

/// 结果页状态：效果图、处理中、离线兜底标记、保存。
@MainActor
@Observable
final class ResultViewModel {
    private let ai: AIEnhanceService

    var resultImage: UIImage?
    var isProcessing: Bool = false
    var isFallback: Bool = false
    var lastError: AppError?

    init(ai: AIEnhanceService) {
        self.ai = ai
    }

    func generate(from arView: ARView) async {
        isProcessing = true
        defer { isProcessing = false }
        let result = await ai.enhancePreview(from: arView)
        resultImage = result.image
        isFallback = result.isFallback
        lastError = result.error
    }

    func retry(from arView: ARView) async {
        await generate(from: arView)
    }

    func save() {
        guard let image = resultImage else { return }
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        } completionHandler: { _, _ in }
    }
}
