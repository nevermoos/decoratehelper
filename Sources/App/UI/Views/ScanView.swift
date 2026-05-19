import SwiftUI
import RealityKit
import ARKit
import AVFoundation

/// 扫描主页（对应 Ardot 设计稿 02 · 识别中 / 03 · 已放置·选中）
struct ScanView: View {
    let client: APIClient
    let capturer: CaptureService
    let canProcessShortcuts: Bool
    var onOpenGuide: () -> Void = {}

    @State private var coordinator: ScanCoordinator? = nil
    @State private var showCapturePreview = false
    @State private var showCaptureHint = false
    @State private var shortcuts = IntentHandling.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !ARWorldTrackingConfiguration.isSupported {
                ContentUnavailableView("需要支持 ARKit 的设备", systemImage: "arkit",
                                       description: Text("请在 iPhone 上体验地面扫描和家具摆放。"))
            } else if AVCaptureDevice.authorizationStatus(for: .video) == .denied
                        || AVCaptureDevice.authorizationStatus(for: .video) == .restricted {
                ContentUnavailableView {
                    Label("需要相机访问权限", systemImage: "camera")
                } actions: {
                    Button("打开系统设置") {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        UIApplication.shared.open(url)
                    }
                }
            } else if let coordinator {
                scanContent(coordinator: coordinator)
            } else {
                DesignTokens.background.ignoresSafeArea()
                    .overlay(ProgressView().tint(DesignTokens.accent))
            }
        }
        .task(id: scenePhase) {
            guard coordinator == nil, ARWorldTrackingConfiguration.isSupported else { return }
            let store = FurnitureStore()
            coordinator = ScanCoordinator(
                store: store,
                placement: PlacementViewModel(store: store),
                panel: FurniturePanelViewModel()
            )
            handleShortcut()
        }
        .onChange(of: shortcuts.pending) { _, _ in handleShortcut() }
        .onChange(of: canProcessShortcuts) { _, _ in handleShortcut() }
        .alert("请先摆放一件家具", isPresented: $showCaptureHint) {
            Button("好", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $showCapturePreview) {
            if let coordinator {
                ResultView(
                    ar: coordinator.ar,
                    vm: ResultViewModel(service: AIEnhanceService(client: client, capturer: capturer)),
                    onDone: { showCapturePreview = false }
                )
            }
        }
    }

    private func handleShortcut() {
        guard canProcessShortcuts, let coordinator, let command = shortcuts.pending else { return }
        shortcuts.pending = nil
        switch command {
        case .select(let type):
            coordinator.placement.deselect()
            if let item = coordinator.panel.select(type) { coordinator.placement.select(item) }
        case .capture:
            if coordinator.placement.items.isEmpty { showCaptureHint = true }
            else { showCapturePreview = true }
        }
    }

    @ViewBuilder
    private func scanContent(coordinator: ScanCoordinator) -> some View {
        ZStack {
            ARViewRepresentable(arView: coordinator.ar.arView)
                .ignoresSafeArea()

            // 顶部暗化，保证状态栏可读
            LinearGradient(
                colors: [.black.opacity(0.45), .clear],
                startPoint: .top, endPoint: .init(x: 0.5, y: 0.18)
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar(coordinator: coordinator)
                    .padding(.horizontal, DesignTokens.padM)
                    .padding(.top, 8)

                if !coordinator.placement.hasSelection {
                    Spacer()
                    focusIndicator
                    Spacer()
                    bottomSelectionArea(coordinator: coordinator)
                } else {
                    Spacer()
                    bottomPropertiesArea(coordinator: coordinator)
                }
            }

            if !coordinator.placement.items.isEmpty {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        captureButton
                            .padding(.trailing, DesignTokens.padM)
                            .padding(.bottom, coordinator.placement.hasSelection ? 236 : 184)
                    }
                }
            }
        }
        .statusBar(hidden: true)
        .onTapGesture { location in
            // 先判断是否点中已放置的家具
            if let furniture = coordinator.ar.furnitureEntity(at: location) {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                coordinator.selectPlaced(furniture)
                return
            }
            // 已选家具类型 → 在地面放置
            if coordinator.placement.selectedItem != nil {
                let results = coordinator.ar.arView.raycast(
                    from: location, allowing: .existingPlaneGeometry, alignment: .horizontal)
                if let first = results.first {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    coordinator.placeSelected(at: first.worldTransform)
                }
            } else {
                coordinator.placement.deselect()
            }
        }
    }

    // MARK: 顶部栏

    private func topBar(coordinator: ScanCoordinator) -> some View {
        HStack(spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onOpenGuide()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DesignTokens.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(DesignTokens.glassFill)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            statusPill(coordinator: coordinator)

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                coordinator.store.clearAll()
                coordinator.placement.deselect()
            } label: {
                Image(systemName: "trash.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DesignTokens.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(DesignTokens.glassFill)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func statusPill(coordinator: ScanCoordinator) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(DesignTokens.accent)
                .frame(width: 7, height: 7)
            Text(statusText(coordinator: coordinator))
                .font(.system(size: DesignTokens.caption, weight: .semibold))
                .foregroundStyle(DesignTokens.textPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(DesignTokens.glassFill)
        .clipShape(Capsule())
    }

    private func statusText(coordinator: ScanCoordinator) -> String {
        if coordinator.placement.hasSelection {
            return "已放置 \(coordinator.placement.items.count) 件"
        } else if coordinator.ar.planeCount == 0 {
            return "正在识别平面…"
        } else {
            return "已检测到 \(coordinator.ar.planeCount) 个平面"
        }
    }

    // MARK: 中心聚焦指示器

    private var focusIndicator: some View {
        ZStack {
            Circle()
                .stroke(DesignTokens.accent.opacity(0.35), lineWidth: 2)
                .frame(width: 150, height: 150)
            Circle()
                .stroke(DesignTokens.accent.opacity(0.85), lineWidth: 2)
                .frame(width: 210, height: 210)
            RoundedRectangle(cornerRadius: 16)
                .stroke(DesignTokens.accent.opacity(0.5),
                        style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                .frame(width: 240, height: 240)
            Circle()
                .fill(DesignTokens.accent.opacity(0.9))
                .frame(width: 8, height: 8)
        }
    }

    // MARK: 底部：选择家具

    private func bottomSelectionArea(coordinator: ScanCoordinator) -> some View {
        VStack(spacing: 12) {
            Text("从下方选择一件家具，点击地面即可放置")
                .font(.system(size: DesignTokens.callout, weight: .medium))
                .foregroundStyle(DesignTokens.textPrimary)

            FurnitureBottomPanel(panel: coordinator.panel, onSelect: { item in
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                coordinator.placement.select(item)
            })
        }
        .padding(.bottom, 8)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusL)
                .fill(DesignTokens.surface.opacity(0.86))
                .background(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.radiusL)
                .stroke(DesignTokens.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusL))
        .padding(.horizontal, 10)
    }

    // MARK: 底部：属性面板

    private func bottomPropertiesArea(coordinator: ScanCoordinator) -> some View {
        PropertiesPanel(placement: coordinator.placement,
                        onDelete: { coordinator.store.deleteSelected() })
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
    }

    // MARK: 拍照生成

    private var captureButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showCapturePreview = true
        } label: {
            ZStack {
                Circle().fill(DesignTokens.accent).frame(width: 60, height: 60)
                Image(systemName: "camera.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.black)
            }
            .shadow(color: DesignTokens.accent.opacity(0.4), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
    }
}
