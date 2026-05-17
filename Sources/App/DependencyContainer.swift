import Foundation

/// 依赖装配单例：向 UI/业务层提供网络客户端与拍照服务等共享实例。
@MainActor
final class DependencyContainer {
    static let shared = DependencyContainer()

    let apiClient: APIClient
    let captureService: CaptureService

    private init() {
        self.apiClient = APIClient(config: .default())
        self.captureService = CaptureService()
    }
}
