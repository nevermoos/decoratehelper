import SwiftUI

struct ResultView: View {
    let ar: ARSessionManager
    @State var vm: ResultViewModel
    let onDone: () -> Void

    @State private var confirmsUpload = false

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("装修预览").font(.title2.bold())
                Spacer()
                Button("返回扫描", action: onDone)
            }

            ZStack {
                if let image = vm.resultImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel("装修预览 · \(vm.style.rawValue)")
                } else if !vm.isProcessing {
                    ContentUnavailableView("暂无预览", systemImage: "camera",
                                           description: Text("请重新拍摄 AR 场景。"))
                }
                if vm.isProcessing {
                    ProgressView()
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let message = vm.message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
            if vm.resultImage != nil {
                HStack {
                    RoundedButton(title: vm.style == .adjusted ? "显示原图" : "本地调色",
                                  icon: "slider.horizontal.3", style: .secondary) {
                        vm.toggleColorAdjustment()
                    }
                    RoundedButton(title: "保存到相册", icon: "square.and.arrow.down") {
                        Task { await vm.save() }
                    }
                }
                if vm.canEnhanceRemotely {
                    Button("云端增强") { confirmsUpload = true }
                }
            }
            Button("重新拍摄") { Task { await vm.capture(ar: ar) } }
        }
        .padding()
        .foregroundStyle(DesignTokens.textPrimary)
        .background(DesignTokens.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await vm.capture(ar: ar) }
        .confirmationDialog("将把这张室内截图上传到已配置的服务。", isPresented: $confirmsUpload,
                            titleVisibility: .visible) {
            Button("上传并增强") { Task { await vm.enhanceRemotely() } }
            Button("取消", role: .cancel) {}
        }
    }
}
