import SwiftUI
import UIKit
import Photos

/// Owns one capture, its current rendition, and the operation shown in the result view.
@MainActor
@Observable
final class ResultViewModel {
    enum Style: String, CaseIterable {
        case original = "原图"
        case adjusted = "调色"
        case cloud = "云端增强"
    }

    private let service: AIEnhanceService
    private var original: UIImage?
    private var adjusted: UIImage?
    private var cloud: UIImage?

    private(set) var style: Style = .original
    private(set) var isProcessing = false
    private(set) var message: String?

    init(service: AIEnhanceService) { self.service = service }

    var canEnhanceRemotely: Bool { service.canEnhanceRemotely }
    var resultImage: UIImage? {
        switch style {
        case .original: original
        case .adjusted: adjusted
        case .cloud: cloud
        }
    }

    func capture(ar: ARSessionManager) async {
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        message = nil
        do {
            original = try await service.capture(ar: ar)
            adjusted = nil
            cloud = nil
            style = .original
        } catch is CancellationError {
            return
        } catch {
            message = "截图失败，请重新拍摄。"
        }
    }

    func toggleColorAdjustment() {
        guard let original, !isProcessing else { return }
        if style == .adjusted {
            style = .original
            return
        }
        adjusted = adjusted ?? service.adjustColors(original)
        if adjusted != nil { style = .adjusted }
        else { message = "调色失败，原图仍可保存。" }
    }

    func enhanceRemotely() async {
        guard let original, canEnhanceRemotely, !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        message = nil
        do {
            cloud = try await service.enhanceRemotely(original)
            try Task.checkCancellation()
            style = .cloud
        } catch is CancellationError {
            return
        } catch {
            message = "云端增强失败，现有预览仍可保存。"
        }
    }

    func save() async {
        guard let resultImage, !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        message = nil
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            message = "请在系统设置中允许添加照片。"
            return
        }
        do {
            try await PhotoSaver.shared.save(resultImage)
            message = "已保存到相册"
        } catch {
            message = "保存失败：\(error.localizedDescription)"
        }
    }
}
