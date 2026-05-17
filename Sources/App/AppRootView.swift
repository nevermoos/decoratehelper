import SwiftUI

/// 根路由：Launch -> Scan。
struct AppRootView: View {
    @State private var showScan = false

    var body: some View {
        if showScan {
            ScanView(
                client: DependencyContainer.shared.apiClient,
                capturer: DependencyContainer.shared.captureService
            )
        } else {
            LaunchView(onStart: { showScan = true })
        }
    }
}
