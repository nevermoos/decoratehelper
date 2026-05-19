import CoreImage
import RealityKit
import UIKit

/// Captures the AR composition and provides optional offline and network processing.
@MainActor
final class AIEnhanceService {
    private let client: APIClient
    private let capturer: CaptureService
    private let context = CIContext()

    init(client: APIClient, capturer: CaptureService) {
        self.client = client
        self.capturer = capturer
    }

    var canEnhanceRemotely: Bool { client.isConfigured }

    func capture(ar: ARSessionManager) async throws -> UIImage {
        ar.setSelectionHidden(true)
        ar.setPlanesHidden(true)
        defer {
            ar.setSelectionHidden(false)
            ar.setPlanesHidden(false)
        }
        guard let image = await capturer.capture(ar.arView), image.size.width > 0, image.size.height > 0 else {
            throw AppError.captureFailed
        }
        try Task.checkCancellation()
        return image
    }

    func adjustColors(_ image: UIImage) -> UIImage? {
        guard let input = CIImage(image: image) else { return nil }
        let output = input.applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: 1.12,
            kCIInputContrastKey: 1.06,
            kCIInputBrightnessKey: 0.015
        ])
        guard let raster = context.createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: raster, scale: image.scale, orientation: image.imageOrientation)
    }

    func enhanceRemotely(_ image: UIImage) async throws -> UIImage {
        try await client.enhance(image)
    }
}
