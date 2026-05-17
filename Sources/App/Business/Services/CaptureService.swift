import Foundation
import RealityKit
import UIKit

/// 拍照服务：截取 AR 场景（含家具与实景）为 UIImage。
@MainActor
final class CaptureService {
    func capture(_ arView: ARView) async -> UIImage? {
        await withCheckedContinuation { continuation in
            arView.snapshot(saveToHDR: false) { image in
                continuation.resume(returning: image)
            }
        }
    }
}
