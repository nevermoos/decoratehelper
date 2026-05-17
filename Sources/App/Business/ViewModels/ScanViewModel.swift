import Foundation
import RealityKit

/// 扫描页状态（桥接 ARSessionManager 的扫描中/平面数量）。
@MainActor
@Observable
final class ScanViewModel {
    private(set) weak var ar: ARSessionManager?

    var isScanning: Bool { ar?.isScanning ?? false }
    var planeCount: Int { ar?.planeCount ?? 0 }

    func bind(_ ar: ARSessionManager) {
        self.ar = ar
    }
}
