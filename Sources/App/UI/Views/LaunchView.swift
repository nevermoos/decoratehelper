import SwiftUI
import AVFoundation

/// 引导页（对应 Ardot 设计稿 01 · Onboarding）
struct LaunchView: View {
    let onEnter: () -> Void

    @State private var requesting = false

    var body: some View {
        ZStack {
            DesignTokens.background.ignoresSafeArea()

            // 顶部柔光
            RadialGradient(
                colors: [DesignTokens.accent.opacity(0.18), .clear],
                center: .top, startRadius: 40, endRadius: 360
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    featureSection
                    enterButton
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DesignTokens.padL)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(DesignTokens.glassFill)
                    .frame(width: 84, height: 84)
                Image(systemName: "house.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
            }
            Text("装修助手")
                .font(.system(size: DesignTokens.titleHero, weight: .bold))
                .foregroundStyle(DesignTokens.textPrimary)
            Text("扫描房间 · 自由摆布家具 · 离线拍照与调色")
                .font(.system(size: DesignTokens.body))
                .foregroundStyle(DesignTokens.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 18)
    }

    private var featureSection: some View {
        VStack(spacing: 12) {
            FeatureRow(icon: "viewfinder", title: "扫描房间",
                       desc: "缓慢移动手机，自动识别地面与墙面")
            FeatureRow(icon: "move.3d", title: "自由摆布家具",
                       desc: "真实比例摆放，阴影帮你确认位置")
            FeatureRow(icon: "camera", title: "拍照保存",
                       desc: "截图保留家具摆放，支持本地调色")
        }
    }

    private var enterButton: some View {
        RoundedButton(title: requesting ? "正在请求相机权限…" : "开始体验") {
            requesting = true
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: onEnter()
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .video) { _ in
                    Task { @MainActor in onEnter() }
                }
            default: onEnter()
            }
        }
        .disabled(requesting)
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let desc: String

    var body: some View {
        GlassCard(radius: DesignTokens.radiusM, padding: 0) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
                    .frame(width: 44, height: 44)
                    .background(DesignTokens.glassFill)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusS))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: DesignTokens.body, weight: .semibold))
                        .foregroundStyle(DesignTokens.textPrimary)
                    Text(desc)
                        .font(.system(size: DesignTokens.caption))
                        .foregroundStyle(DesignTokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(DesignTokens.padM)
        }
    }
}
