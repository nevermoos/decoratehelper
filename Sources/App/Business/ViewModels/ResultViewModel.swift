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
    var saveMessage: String?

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

    /// 保存效果图到相册。
    /// 先栅格化为带 CGImage 的 UIImage：若图片底层为 CIImage（或无位图），
    /// `PHAssetChangeRequest.creationRequestForAsset(from:)` 会抛出未捕获的
    /// Objective-C 异常导致崩溃；先栅格化可彻底规避该崩溃。
    func save() {
        saveMessage = nil
        guard let source = resultImage, let image = Self.flatten(source) else {
            saveMessage = "没有可保存的图片"
            return
        }
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        } completionHandler: { [weak self] success, error in
            Task { @MainActor in
                if success {
                    self?.saveMessage = "已保存到相册"
                } else {
                    self?.saveMessage = "保存失败：\(error?.localizedDescription ?? "未知错误")"
                }
            }
        }
    }

    /// 将图片栅格化为带 CGImage 的 UIImage（CIImage 兜底也能安全保存）。
    private static func flatten(_ image: UIImage) -> UIImage? {
        if let cg = image.cgImage {
            return UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
        }
        let size = image.size
        UIGraphicsBeginImageContextWithOptions(size, false, image.scale)
        image.draw(in: CGRect(origin: .zero, size: size))
        let result = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return result
    }
}
