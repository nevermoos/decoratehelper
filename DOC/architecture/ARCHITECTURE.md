# 架构设计（Architecture / 工作文档）

> 视角：工程。本文记录 DecorateHelper 的分层架构、单一数据源原则、核心模块职责、数据流与关键流程，并标注 AR / RealityKit 的关键决策与已知限制。产品定义见 [产品文档](../product/PRODUCT.md)。

---

## 1. 架构总览

采用 **「UI（SwiftUI）→ 协调器 → 单一状态源 → 渲染器」** 的单向数据流，结合 iOS 26 的 Observation 框架（`@Observable` + `@MainActor`）。核心约束：

- **单一真相源**：家具的增删改查全部收敛到 `FurnitureStore`，`ARSessionManager` 只做单向渲染，杜绝双份状态互相漂移。
- **状态与渲染解耦**：通过 `FurnitureSceneRenderer` 协议隔离「有哪些家具 / 各自变换」与「如何画到 RealityKit」。
- **协调器聚散**：`ScanCoordinator` 把 SwiftUI 页面、状态层、渲染层、服务层接线在一起，页面本身保持轻量。

```text
┌─────────────────────────── UI 层 (SwiftUI) ───────────────────────────┐
│  AppRootView · LaunchView · ScanView · ResultView                     │
│  FurnitureBottomPanel · PropertiesPanel · ModelStatusCard             │
└───────────────▲───────────────────────────────────▲──────────────────┘
                │ 用户事件                             │ 观察 @Observable
                ▼                                     │
┌──────────────────────── 协调层 (Coordination) ────────────────────────┐
│  ScanCoordinator（持有 store/placement/panel/localModel/client/capturer）│
└───────────────▲───────────────────────────────────▲──────────────────┘
                │                                     │
   ┌────────────┴───────────┐         ┌──────────────┴──────────────┐
   │  状态层 (State)         │         │  视图模型 (ViewModels)        │
   │  FurnitureStore         │◄─持有───│  PlacementViewModel          │
   │  (单一真相源)           │         │  FurniturePanelViewModel      │
   └────────────┬───────────┘         │  ResultViewModel              │
                │ renderer            └───────────────────────────────┘
                ▼
   ┌─────────────────────── 渲染层 (Render) ───────────────────────────┐
   │  ARSessionManager : FurnitureSceneRenderer（RealityKit / ARKit）   │
   └───────────────────────────────────────────────────────────────────┘
                ▲
                │ 使用
   ┌────────────┴─────────── 服务 / 领域层 ────────────────────────────┐
   │  LocalAIModelService · ModelDownloadManager · MultimodalInference  │
   │  AIEnhanceService · APIClient · CaptureService · FurnitureCatalog  │
   │  AppSettings · DependencyContainer · IntentHandling               │
   └───────────────────────────────────────────────────────────────────┘
```

---

## 2. 核心模块职责

### 2.1 入口与路由
- **`DecorateHelperApp`**（`@main`）：装配 `AppRootView`，并通过 `onContinueUserActivity` 接入 Siri 意图（`PlaceFurnitureIntent` / `CapturePreviewIntent`）。
- **`AppRootView`**：根路由。`ZStack` 中 `ScanView` 作为主页，`LaunchView` 作为浮层；`showGuide` 初始值取 `!AppSettings.shared.hasSeenGuide`。进入引导页后设 `hasSeenGuide = true` 并淡出。
- **`DependencyContainer`**：`@MainActor` 单例，向各层提供 `APIClient` / `CaptureService` / `LocalAIModelService`（默认 Qwen-VL spec）共享实例。

### 2.2 协调层
- **`ScanCoordinator`**：把共享 `FurnitureStore` 设为 `ARSessionManager` 的 `renderer`；接线 `placement.onShowSelectionBox / onHideSelectionBox` → 渲染层选择框；提供 `selectPlaced(_:)` / `placeSelected(at:)` / `takePhoto(completion:)`。拍照前后临时隐藏选择框与半透明地面，避免入镜。

### 2.3 状态层（单一真相源）
- **`FurnitureStore`**（`@MainActor @Observable`）：管理 `items: [PlacedFurniture]`、`selectedID`、`activeType`。对外暴露放置 / 选中 / 旋转 / 缩放 / 删除 / 清空 / 切换活动类型；所有变换变更后通过 `renderer?.updateFurniture(_:)` 单向下发。旋转 / 缩放调用 `updateFurniture` 时**保留实体当前世界位置**，仅更新朝向与缩放，避免被拖拽过的家具回弹。
- **`FurnitureSceneRenderer`**（协议）：`addFurniture` / `updateFurniture` / `removeFurniture` / `clearFurniture` / `entity(for:)` / `id(for:)`，把状态与渲染解耦。

### 2.4 渲染层
- **`ARSessionManager`**（`@MainActor @Observable`）：管理 `ARView` 会话、平面检测与可视化、家具实体生命周期、选择框、拖拽手势。
  - `configure()`：`ARWorldTrackingConfiguration` 开启水平 / 垂直平面检测、`environmentTexturing`、LiDAR `sceneReconstruction`（若支持）、自动对焦、`worldAlignment = .gravity`；并以 `renderOptions.subtracting(.disableGroundingShadows)` 确保自动接触阴影开启。
  - 平面以 `SimpleMaterial` 青色半透明（alpha 0.32）呈现，随 ARKit 细化实时更新网格尺寸。
  - 选择框为 12 条棱拼出的线框 `Entity`，挂到选中实体下并生成碰撞形状保持可选中。
  - 家具实体挂到 `AnchorEntity(world: identity)`，自身持有世界变换，便于 `installGestures([.translation])` 直接改写 `entity.transform`。

### 2.5 视图模型
- **`PlacementViewModel`**：UI 与 `FurnitureStore` 之间的摆放交互面。提供 `selectedItem` / `rotationDeg` / `scaleFactor` / `items` / `hasSelection`，以及 `select(_:)` / `selectEntity(_:)` / `didPlace(_:)` / `deselect()` / `rotateTo` / `scaleTo`（clamp 0.1–3.0）。
- **`FurniturePanelViewModel`**：暴露 `allItems`（来自 `FurnitureCatalog.shared.allItems`）供底部面板渲染。
- **`ResultViewModel`**：结果页状态机。桥接 `LocalAIModelService` 的下载 / 就绪状态；`generate(from:)` 调 `AIEnhanceService.enhancePreview` 出图；`save()` 含相册权限判断与零尺寸 / `CIImage` 栅格化防护，避免崩溃。

### 2.6 家具领域
- **`FurnitureType`**：12 种类型枚举（含 `unknown` Codable 兜底），附 `displayName` / `icon`（SF Symbols） / `isSmall`。
- **`FurnitureItem`**：类型、展示名、图标、配色、`Dimensions`（cm）；`buildEntity()` 程序化生成真实比例 `ModelEntity`。
- **`FurnitureCatalog`**：单例，集中维护 12 件家具真实尺寸与配色，`allItems` 按推荐顺序（大件在前、小件在后）返回。
- **`PlacedFurniture`**：已放置实例（类型 + `FurnitureItem` + `FurnitureTransform`），可 Codable 以便持久化 / 意图传递。

### 2.7 服务层
- **`LocalAIModelService`**（`@MainActor @Observable`）：串联「下载 → 校验 → 加载 → 推理」。状态机 `ModelStatus`：`notDownloaded` / `downloading` / `paused` / `verifying` / `loading` / `ready` / `failed`。`restore(prompt:inputImage:)` 在 `isReady` 时调用引擎。
- **`ModelDownloadManager`**：断点下载、进度与状态回调；`ModelSpec.qwenVLDefault` 默认约 3GB（远程地址为占位，待替换真实链接）。
- **`MultimodalInferenceEngine`** + **`StubMultimodalInferenceEngine`**：推理协议与占位实现；接入 MLX / llama.cpp 只需替换引擎。
- **`AIEnhanceService`**：编排截图 → 优先端侧 `localModel.restore` → 否则云端 `client.enhance` → 仍失败回退原图（`isFallback`）。
- **`APIClient`**：云端增强请求（`AI_USE_MOCK` 可走 Mock）；`Config/App-Info.plist` 提供 `AIEndpointBaseURL` / `AIEndpointAPIKey` 占位。
- **`CaptureService`**：基于 `ARView` 截图 / 拍照，返回 `UIImage`。
- **`AppSettings`**：`@MainActor @Observable` 单例，持久化 `hasSeenGuide` / `preferLocalModel` 到 `UserDefaults`。
- **`IntentHandling`**：处理 Siri 意图，转发到共享协调 / 状态层。

---

## 3. 数据流（单向）

```text
用户操作（SwiftUI 手势 / 按钮）
   │
   ▼
ScanView / 视图模型（PlacementViewModel 等）
   │ 调用语义方法
   ▼
FurnitureStore（唯一真相源，修改 items / 变换）
   │ renderer?.updateFurniture / addFurniture / ...
   ▼
ARSessionManager（FurnitureSceneRenderer 实现）
   │ 改写 RealityKit 实体
   ▼
ARView 渲染（地面半透明、家具、自动阴影）
   │ @Observable 变化自动驱动 SwiftUI 刷新
   └──────────────► 面板 / 选择框 / 状态卡更新
```

---

## 4. 关键流程

### 4.1 放置家具
1. 底部面板 `select(item)` → `PlacementViewModel.select` → `store.setActiveType`。
2. 点击地面 → `ScanView` 命中平面 → `ScanCoordinator.placeSelected(at:)` → `store.placeActive(at:)` 新建 `PlacedFurniture` 并 `renderer.addFurniture`。
3. `placement.didPlace(entity)` 同步滑杆并显示选择框（带触感反馈）。

### 4.2 选中 / 编辑
- 点击家具 → `ARSessionManager.furnitureEntity(at:)` 回溯根实体 → `coordinator.selectPlaced` → `placement.selectEntity` → `store.select` + `onShowSelectionBox`。
- 旋转 / 缩放 → `PlacementViewModel.rotateTo / scaleTo` → `store.setSelectedRotation / setSelectedScale` → `renderer.updateFurniture`（仅更新朝向 / 缩放，保留位置）。
- 拖拽 → RealityKit 平移手势直接改写 `entity.transform`（渲染层），状态层位置随后同步。
- 删除 / 清空 → `store.deleteSelected / clearAll` → `renderer.removeFurniture / clearFurniture`。

### 4.3 拍照出图
1. `ScanView` 拍照 → `coordinator.takePhoto` 临时隐藏选择框与半透明地面 → `CaptureService.capture`。
2. 进入 `ResultView` → `ResultViewModel.generate` → `AIEnhanceService.enhancePreview`：端侧优先，云端兜底，失败回退原图。
3. 用户保存：`ResultViewModel.save` 权限校验 + 栅格化后写入相册。

### 4.4 端侧模型下载
- 引导页 / 结果页 `ModelStatusCard` 展示 `LocalAIModelService.status`；`ensureDownloaded / pauseDownload / cancelDownload`。
- `ModelDownloadManager` 进度 → `onProgress` → `downloadProgress`；状态变更 → `applyDownloadState` → 完成后 `loadAndReady` 加载引擎 → `.ready`。

---

## 5. AR / RealityKit 关键决策

- **自动接触阴影（iOS 26）**：`DirectionalLight` / `AmbientLight` 与 `castsShadow` 在 iOS 26 RealityKit 已移除；阴影改为 `renderOptions.subtracting(.disableGroundingShadows)`（默认即开）。手动光照代码已删除。
- **半透明地面**：`SimpleMaterial` 青色 `tint` alpha 0.32，`addPlaneMesh` 随平面细化更新尺寸。
- **LiDAR 网格重建**：`supportsSceneReconstruction(.meshWithClassification)` 为真时开启，提升平面识别；非 LiDAR 自动跳过。
- **线程模型**：`ARSessionDelegate` 在后台线程回调，经 `ARDelegateBridge`（`@preconcurrency` + `@MainActor` 方法）转发到主线程 `manager`，仅做轻量平面反馈。

---

## 6. 构建系统

- `generate_xcodeproj.rb` 自动扫描 `Sources/**/*.swift` 生成 `decorateHelper.xcodeproj`，并将 `Config/App-Info.plist` 绑定为 `INFOPLIST_FILE`。
- **新增源文件后必须重跑该脚本**，否则不会编入工程。
- 编译校验命令：

  ```bash
  xcodebuild -scheme decorateHelper -destination 'generic/platform=iOS Simulator' build
  ```

---

## 7. 测试

- `Tests/` 下含少量 Swift 单元测试（家具建模、状态层逻辑等），可用 `xcodebuild test` 运行。建议后续补充 `FurnitureStore` 状态变更、`AIEnhanceService` 兜底路径的断言。

---

## 8. 已知限制与后续

- **推理为占位**：`StubMultimodalInferenceEngine` 仅做拟真，未接入真实 Qwen-VL 权重；`remoteURL` 为占位地址，需替换为真实可下载链接。
- **线程安全**：`ARDelegateBridge` 当前仅做轻量转发，后续如需严格安全可改为显式 `hop` 到 MainActor。
- **无持久化方案**：`PlacedFurniture` 已可 Codable，但尚未实现摆放方案的本地保存（见产品路线图「多房间 / 方案保存」）。
- **家具为程序化建模**：暂无贴图 / 品牌模型导入，材质为单色 `SimpleMaterial`。

---

*最后更新：2026-08-05*
