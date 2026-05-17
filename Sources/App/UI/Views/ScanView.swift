import SwiftUI
import RealityKit

/// 扫描页业务编排：聚合 AR 会话、放置交互、家具面板、AI 出图与意图处理。
@MainActor
@Observable
final class ScanCoordinator {
    let ar: ARSessionManager
    let interactor: PlacementInteractor
    let placement: PlacementViewModel
    let panel: FurniturePanelViewModel
    let result: ResultViewModel
    let intentHandling = IntentHandling.shared

    init(client: APIClient, capturer: CaptureService) {
        self.ar = ARSessionManager()
        self.interactor = PlacementInteractor(arView: self.ar.arView)
        self.placement = PlacementViewModel(interactor: self.interactor)
        self.panel = FurniturePanelViewModel()
        self.result = ResultViewModel(ai: AIEnhanceService(client: client, capturer: capturer))

        intentHandling.onPlace = { [weak self] type in
            guard let self else { return }
            if let item = self.panel.select(type) {
                self.placement.select(item)
            }
        }
        intentHandling.onCapture = { [weak self] in
            Task { await self?.captureAndGenerate() }
        }
    }

    /// 在射线命中的平面处放置当前选中的家具。
    func placeSelected(at transform: matrix_float4x4) {
        guard let item = placement.selectedItem else { return }
        let entity = ar.place(item, at: transform)
        placement.didPlace(entity)
        intentHandling.donatePlace(item.type)
    }

    func captureAndGenerate() async {
        await result.generate(from: ar.arView)
    }
}

/// AR 扫描主页面：组合摄像头预览、状态提示、家具选择面板、属性面板与出图入口。
struct ScanView: View {
    let client: APIClient
    let capturer: CaptureService

    @State private var coordinator: ScanCoordinator?
    @State private var showResult = false

    var body: some View {
        Group {
            if let coordinator {
                scanContent(coordinator)
            } else {
                Color.clear.overlay(ProgressView())
            }
        }
        .task {
            coordinator = ScanCoordinator(client: client, capturer: capturer)
        }
    }

    @ViewBuilder
    private func scanContent(_ coordinator: ScanCoordinator) -> some View {
        ZStack {
            ARViewRepresentable(arView: coordinator.ar.arView)
                .ignoresSafeArea()
                .onTapGesture { location in
                    let results = coordinator.ar.arView.raycast(
                        from: location,
                        allowing: .existingPlaneInfinite,
                        alignment: .any
                    )
                    if let first = results.first {
                        coordinator.placeSelected(at: first.worldTransform)
                    }
                }

            VStack {
                HStack {
                    if coordinator.ar.planeCount == 0 {
                        GlassCard { Text("正在检测平面…").font(.subheadline) }
                    } else {
                        GlassCard { Text("已检测到 \(coordinator.ar.planeCount) 个平面").font(.subheadline) }
                    }
                    Spacer()
                }
                .padding()

                Spacer()

                VStack(spacing: 12) {
                    if coordinator.placement.selectedItem != nil {
                        PropertiesPanel(placement: coordinator.placement) {
                            coordinator.placement.removeSelected()
                        }
                        .padding(.horizontal)
                    }

                    FurnitureBottomPanel(panel: coordinator.panel) { item in
                        coordinator.placement.select(item)
                    }

                    HStack(spacing: 12) {
                        RoundedButton(title: "拍照生成") {
                            Task {
                                await coordinator.captureAndGenerate()
                                showResult = true
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .fullScreenCover(isPresented: $showResult) {
            ResultView(arView: coordinator.ar.arView, vm: coordinator.result) {
                showResult = false
            }
        }
    }
}
