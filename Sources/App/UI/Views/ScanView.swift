import ARKit
import AVFoundation
import RealityKit
import SwiftUI

struct ScanView: View {
    let initialTool: RoomTool
    let client: APIClient
    let capturer: CaptureService
    let coveredByExample: Bool
    let onClose: () -> Void
    let onDemo: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var coordinator: ScanCoordinator?
    @State private var cameraAccess = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var shortcuts = IntentHandling.shared
    @State private var preview: CapturedPreview?
    @State private var confirmation: RoomAction?
    @State private var capturing = false
    @State private var expandsSunlight = true

    private enum RoomAction {
        case newRoom, northReset, exit, clearFurniture

        var title: String {
            switch self {
            case .newRoom: "扫描下一个房间？"
            case .northReset: "为日照重新扫描？"
            case .exit: "离开当前房间？"
            case .clearFurniture: "移除所有家具？"
            }
        }

        var explanation: String {
            switch self {
            case .newRoom, .exit: "当前房间的家具和窗角会被清除。可先保存一张预览。"
            case .northReset: "这个房间尚未对齐真北。重新扫描会清除当前布局。"
            case .clearFurniture: "会保留房间扫描和窗户标定。"
            }
        }

        var action: String {
            switch self {
            case .newRoom, .northReset: "重新扫描"
            case .exit: "离开房间"
            case .clearFurniture: "移除家具"
            }
        }
    }

    var body: some View {
        Group {
            if !ARWorldTrackingConfiguration.isSupported {
                unavailable("需要支持 ARKit 的设备", description: "可先在示例房间体验日照计算。")
            } else if cameraAccess == .denied || cameraAccess == .restricted {
                unavailable("需要相机访问权限", description: "请在系统设置中允许相机，用于识别房间和窗框。",
                            showSettings: true)
            } else if let coordinator {
                workspace(coordinator)
            } else {
                ProgressView("正在准备相机…").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(DesignTokens.background.ignoresSafeArea())
        .task(id: scenePhase) { await prepareCamera() }
        .task(id: coordinator?.tool) {
            guard let coordinator, scenePhase == .active else { return }
            coordinator.resume()
            if coordinator.tool == .sunlight { await coordinator.prepareSunlight() }
        }
        .onChange(of: coordinator?.ar.floorPlane) { _, _ in coordinator?.floorChanged() }
        .onChange(of: coordinator?.study.result) { _, _ in coordinator?.renderResult() }
        .onChange(of: coordinator?.ar.isTracking) { _, _ in coordinator?.refreshVisibility() }
        .onChange(of: shortcuts.pending) { _, _ in consumeShortcut() }
        .onChange(of: coveredByExample) { _, covered in
            if covered { coordinator?.pause() }
            else if scenePhase == .active { coordinator?.resume() }
        }
        .onDisappear { coordinator?.pause() }
        .sheet(item: $preview, onDismiss: {
            if scenePhase == .active && !coveredByExample { coordinator?.resume() }
        }) { preview in
            ResultView(vm: ResultViewModel(service: imageService, original: preview.image)) {
                self.preview = nil
            }
        }
        .confirmationDialog(confirmation?.title ?? "", isPresented: Binding(
            get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { action in
            Button(action.action, role: .destructive) { perform(action) }
            Button("取消", role: .cancel) {}
        } message: { action in Text(action.explanation) }
    }

    private var imageService: AIEnhanceService { AIEnhanceService(client: client, capturer: capturer) }

    private func workspace(_ room: ScanCoordinator) -> some View {
        GeometryReader { layout in
            ZStack {
                ARViewRepresentable(arView: room.ar.arView)
                    .onTapGesture(coordinateSpace: .local) { point in room.tapScene(at: point) }
                    .simultaneousGesture(DragGesture(minimumDistance: 12)
                        .onChanged { room.dragFurniture(from: $0.startLocation, to: $0.location) }
                        .onEnded { _ in room.finishDrag() })
                    .ignoresSafeArea()
                    .accessibilityHidden(true)

                VStack(spacing: 0) {
                    toolbar(room)
                    Spacer(minLength: 50)
                    accessoryPanel(room)
                        .frame(maxHeight: layout.size.height * 0.55, alignment: .bottom)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }
                .frame(maxWidth: 700)
            }
        }
    }

    private func toolbar(_ room: ScanCoordinator) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button { request(.exit, if: room.hasLayout) } label: {
                    Image(systemName: "chevron.left").frame(width: 40, height: 40)
                }
                .accessibilityLabel("返回首页")

                Picker("房间工具", selection: Binding(
                    get: { room.tool }, set: { room.selectTool($0) }
                )) {
                    ForEach(RoomTool.allCases) { tool in
                        Label(tool.title, systemImage: tool.symbol).tag(tool)
                    }
                }
                .pickerStyle(.segmented)

                Menu {
                    Button("下一个房间", systemImage: "arrow.clockwise") { request(.newRoom, if: room.hasLayout) }
                    if !room.store.items.isEmpty {
                        Button("清空家具", systemImage: "trash", role: .destructive) { confirmation = .clearFurniture }
                    }
                    Toggle("扫描辅助面", isOn: Binding(
                        get: { room.showsGuides },
                        set: { room.showsGuides = $0; room.refreshVisibility() }
                    ))
                    Toggle("家具模式显示光斑", isOn: Binding(
                        get: { room.includesSunlightInFurniture },
                        set: { room.includesSunlightInFurniture = $0; room.refreshVisibility() }
                    ))
                    Button("打开日照示例", systemImage: "square.dashed", action: onDemo)
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: 40, height: 40)
                }
                .accessibilityLabel("房间选项")
            }

            if let message = room.ar.sessionMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(DesignTokens.sunlight)
            } else {
                HStack(spacing: 14) {
                    Label(room.ar.floorPlane == nil ? "寻找地面" : "地面已识别",
                          systemImage: room.ar.floorPlane == nil ? "viewfinder" : "checkmark.circle")
                    Label("墙面 \(room.ar.wallCount)", systemImage: "square.split.2x1")
                    if room.ar.northAligned { Label("真北", systemImage: "location.north.line") }
                    if room.ar.isScanning && !room.ar.isTracking { Text("正在追踪") }
                }
                .font(.caption).foregroundStyle(DesignTokens.textSecondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DesignTokens.background.opacity(0.90), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 12)
        .foregroundStyle(DesignTokens.textPrimary)
    }

    private func accessoryPanel(_ room: ScanCoordinator) -> some View {
        ViewThatFits(in: .vertical) {
            panelContents(room).fixedSize(horizontal: false, vertical: true)
            ScrollView { panelContents(room) }
                .scrollBounceBehavior(.basedOnSize)
        }
        .background(DesignTokens.background.opacity(0.92), in: RoundedRectangle(cornerRadius: 22))
        .foregroundStyle(DesignTokens.textPrimary)
    }

    private func panelContents(_ room: ScanCoordinator) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let notice = room.notice {
                Text(notice).font(.footnote).foregroundStyle(DesignTokens.sunlight)
            }
            if room.tool == .furniture {
                furnitureTools(room)
            } else {
                sunlightTools(room)
            }
            if room.ar.isTracking && (!room.store.items.isEmpty || room.study.window.state == .confirmed) {
                Button {
                    Task { await capture(room) }
                } label: {
                    Label(capturing ? "正在拍摄…" : "拍摄预览", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(capturing)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private func furnitureTools(_ room: ScanCoordinator) -> some View {
        if room.placement.hasSelection {
            PropertiesPanel(placement: room.placement, onDelete: { room.removeSelectedFurniture() }) {
                room.cancelFurniturePlacement()
            }
        } else {
            HStack {
                Text(room.placement.selectedItem.map { "点按地面放置\($0.displayName)" } ??
                     (room.ar.floorPlane == nil ? "缓慢移动设备以识别地面" : "选择一件家具"))
                    .font(.headline)
                Spacer()
                if room.placement.selectedItem != nil {
                    Button("取消") { room.cancelFurniturePlacement() }.font(.subheadline)
                }
            }
            FurnitureBottomPanel(panel: room.panel, onSelect: { room.chooseFurniture($0) })
        }
    }

    @ViewBuilder
    private func sunlightTools(_ room: ScanCoordinator) -> some View {
        if !room.ar.northAligned {
            Text("对齐真北").font(.headline)
            switch room.locationState {
            case .locating:
                ProgressView("正在获取定位…")
            case .denied:
                Text("允许定位后才能在实景中计算方位。").font(.subheadline)
                Button("打开系统设置", action: openSettings)
            default:
                Text(room.needsNorthReset ? "当前布局没有北向基准。重新扫描后，家具和日照将共享同一空间。"
                     : "实景计算需要当前位置和真北方向。")
                    .font(.subheadline).foregroundStyle(DesignTokens.textSecondary)
            }
            if room.locationState != .locating {
                Button(room.locationState == .unavailable ? "重试定位" : "开启日照扫描") {
                    if room.needsNorthReset {
                        confirmation = .northReset
                    } else {
                        Task { await room.prepareSunlight() }
                    }
                }
                .buttonStyle(.borderedProminent).tint(DesignTokens.accent)
                Button("试用示例", action: onDemo).font(.subheadline)
            }
        } else if room.study.window.state == .confirmed {
            HStack {
                Text(room.study.windowLabel.isEmpty ? "当前窗户" : room.study.windowLabel).font(.headline)
                Spacer()
                Button("重画窗户") {
                    room.study.clearWindow()
                    room.windowChanged()
                }
                .font(.subheadline)
            }
            SunlightReadout(result: room.study.result)
            DisclosureGroup("日期与时间", isExpanded: $expandsSunlight) {
                SunlightControls(study: room.study).padding(.top, 7)
            }
            .tint(DesignTokens.sunlight)
        } else {
            let count = room.study.window.vertices.count
            Text("标定窗框 · \(count)/4").font(.headline)
            Text(windowInstruction(room)).font(.subheadline).foregroundStyle(DesignTokens.textSecondary)
            HStack {
                Button("撤销") {
                    room.study.undoCorner()
                    room.windowChanged()
                }
                .disabled(count == 0)
                Button("重画") {
                    room.study.clearWindow()
                    room.windowChanged()
                }
                .disabled(count == 0)
                Spacer()
                Button("计算日照") {
                    room.study.confirm()
                    room.windowChanged()
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.sunlight)
                .disabled(!room.canPickWindow || !room.study.window.canConfirm)
            }
            .buttonStyle(.bordered)
        }
    }

    private func windowInstruction(_ room: ScanCoordinator) -> String {
        guard room.canPickWindow else { return "缓慢环视，先识别地面与窗户所在的墙。定位精度受现场环境影响。" }
        if room.study.window.vertices.count == 4 && !room.study.window.canConfirm {
            return "四个点未形成有效窗框，请撤销并沿窗框顺序重选。"
        }
        return "从房间内沿窗框边缘依次点选四个角。"
    }

    private func unavailable(_ title: String, description: String, showSettings: Bool = false) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "arkit")
        } description: {
            Text(description)
        } actions: {
            if showSettings { Button("打开系统设置", action: openSettings).buttonStyle(.bordered) }
            Button("试用日照示例", action: onDemo).buttonStyle(.bordered)
            Button("返回首页", action: onClose)
        }
    }

    private func prepareCamera() async {
        guard scenePhase == .active, !coveredByExample, preview == nil else { coordinator?.pause(); return }
        guard ARWorldTrackingConfiguration.isSupported else { return }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        guard !Task.isCancelled else { return }
        cameraAccess = AVCaptureDevice.authorizationStatus(for: .video)
        guard cameraAccess == .authorized else { coordinator?.pause(); return }
        if coordinator == nil { coordinator = ScanCoordinator(tool: initialTool) }
        coordinator?.resume()
        consumeShortcut()
    }

    private func consumeShortcut() {
        guard let room = coordinator, let command = shortcuts.pending else { return }
        shortcuts.pending = nil
        switch command {
        case .select(let type):
            if let item = room.panel.select(type) { room.chooseFurniture(item) }
        case .capture:
            if room.store.items.isEmpty && room.study.window.state != .confirmed {
                room.notice = "请先摆放家具或完成窗户标定，再拍摄预览。"
            } else {
                Task { await capture(room) }
            }
        case .sunlight(let day, let minutes, let label):
            room.selectTool(.sunlight)
            room.study.setClock(day: day, minutes: minutes)
            if let label { room.study.windowLabel = label }
        }
    }

    private func request(_ action: RoomAction, if requiresConfirmation: Bool) {
        if requiresConfirmation { confirmation = action }
        else { perform(action) }
    }

    private func perform(_ action: RoomAction) {
        guard let room = coordinator else { return }
        switch action {
        case .exit:
            room.pause()
            onClose()
        case .newRoom:
            room.nextRoom()
            if room.tool == .sunlight { Task { await room.prepareSunlight() } }
        case .northReset:
            Task { await room.prepareSunlight(allowNewRoom: true) }
        case .clearFurniture:
            room.clearFurniture()
        }
    }

    private func capture(_ room: ScanCoordinator) async {
        guard !capturing, room.ar.isTracking else { return }
        capturing = true
        room.setCaptureInProgress(true)
        defer {
            room.setCaptureInProgress(false)
            capturing = false
        }
        do {
            let image = try await imageService.capture(ar: room.ar)
            room.pause()
            preview = .init(image: image)
        } catch is CancellationError {
        } catch {
            room.notice = "截图失败，请稍后重新拍摄。"
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

private struct CapturedPreview: Identifiable {
    let id = UUID()
    let image: UIImage
}
