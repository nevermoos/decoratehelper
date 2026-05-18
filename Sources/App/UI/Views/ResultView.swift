import SwiftUI
import RealityKit

/// 结果页：展示 AI 效果图（或离线兜底原图），支持保存 / 重新生成 / 返回。
struct ResultView: View {
    let arView: ARView
    let vm: ResultViewModel
    let onDone: () -> Void

    var body: some View {
        ZStack {
            DesignTokens.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Text("装修效果图")
                        .font(.title.bold())

                    if let image = vm.resultImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard, style: .continuous))
                            .padding(.horizontal)
                    } else {
                        ProgressView()
                    }

                    if vm.isFallback {
                        Text("当前为离线预览（原图）")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }

                    if vm.isProcessing {
                        ProgressView("生成中…")
                    }

                    HStack(spacing: 12) {
                        RoundedButton(title: "保存到相册") { vm.save() }
                        RoundedButton(title: "重新生成") {
                            Task { await vm.retry(from: arView) }
                        }
                    }
                    .padding(.horizontal)

                    if let msg = vm.saveMessage {
                        Text(msg)
                            .font(.footnote)
                            .foregroundStyle(msg.hasPrefix("已保存") ? .green : .orange)
                            .padding(.horizontal)
                    }

                    Button("返回扫描") { onDone() }
                        .padding(.bottom)
                }
                .padding(.vertical)
            }
        }
    }
}
