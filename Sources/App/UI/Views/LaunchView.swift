import SwiftUI
import AVFoundation

/// 启动引导页：价值主张 + 使用步骤 + 相机授权前置。
struct LaunchView: View {
    let onStart: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [DesignTokens.background, DesignTokens.surface],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text("decorateHelper")
                        .font(.largeTitle.bold())
                    Text("用 AR 预览你的家具摆放")
                        .foregroundStyle(.secondary)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("使用步骤").font(.headline)
                        Text("1. 扫描房间地面与墙面\n2. 从底部选择家具并放置\n3. 拖拽 / 旋转 / 缩放调整\n4. 拍照生成 AI 效果图")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: 340)

                RoundedButton(title: "开始扫描", action: requestAndStart)
                    .frame(maxWidth: 340)
            }
            .padding()
        }
    }

    private func requestAndStart() {
        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async { self.onStart() }
        }
    }
}
