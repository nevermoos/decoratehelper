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

        // 所有存储属性初始化完成后再设置捕获 self 的闭包，避免初始化顺序报错。
        self.placement.onShowSelectionBox = { [weak self] entity in
            self?.ar.showSelectionBox(for: entity)
        }
        self.placement.onHideSelectionBox = { [weak self] in
            self?.ar.hideSelectionBox()
        }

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
        // 拍照时隐藏检测平面与选择框，确保只有家具被拍进照片。
        ar.setPlanesHidden(true)
        ar.setSelectionHidden(true)
        await result.generate(from: ar.arView)
        ar.setPlanesHidden(false)
        ar.setSelectionHidden(false)
    }

    /// 选中已放置的家具以弹出其专属编辑栏。
    func selectPlaced(_ entity: ModelEntity) {
        placement.selectEntity(entity)
    }

    /// 删除当前选中家具：同步清理场景与已放置列表，并隐藏编辑栏。
    func removeSelected() {
        guard let entity = placement.selectedEntity else { return }
        ar.remove(entity)
        placement.deselect()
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
                    // 1) 优先命中已放置的家具 -> 选中并弹出编辑栏
                    if let furniture = coordinator.ar.furnitureEntity(at: location) {
                        coordinator.selectPlaced(furniture)
                        return
                    }
                    // 2) 未命中家具
                    if coordinator.placement.selectedItem != nil {
                        // 已选家具类型：在射线命中的平面处放置新家具（初始放置逻辑不变）
                        let results = coordinator.ar.arView.raycast(
                            from: location,
                            allowing: .existingPlaneInfinite,
                            alignment: .any
                        )
                        if let first = results.first {
                            coordinator.placeSelected(at: first.worldTransform)
                        }
                    } else {
                        // 未选家具且点击空白：隐藏编辑栏
                        coordinator.placement.deselect()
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
                    if coordinator.placement.selectedEntity != nil {
                        PropertiesPanel(placement: coordinator.placement) {
                            coordinator.removeSelected()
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
