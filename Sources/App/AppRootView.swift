import SwiftUI

/// 根路由：引导页（首启动或手动进入）浮层 + 扫描主页。
struct AppRootView: View {
    @State private var container = DependencyContainer.shared
    @State private var showGuide: Bool

    init() {
        _showGuide = State(initialValue: !AppSettings.shared.hasSeenGuide)
    }

    var body: some View {
        ZStack {
            ScanView(
                client: container.apiClient,
                capturer: container.captureService,
                canProcessShortcuts: !showGuide,
                onOpenGuide: { showGuide = true }
            )

            if showGuide {
                LaunchView(onEnter: {
                    AppSettings.shared.hasSeenGuide = true
                    withAnimation(.easeInOut(duration: 0.3)) { showGuide = false }
                })
                .transition(.opacity)
                .zIndex(10)
            }
        }
    }
}
