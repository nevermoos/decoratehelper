# 系统架构设计 + 任务分解 · decorateHelper（ARKit 室内装修预览 App）

> 角色：架构师（高见远 / Bob）
> 输入：产品经理 PRD（MVP/P0）+ 已拍板的工程决策
> 技术基线：Swift 6 · SwiftUI · RealityKit · ARKit · Intents · iOS 17.0 · XcodeGen · 零第三方依赖

---

## 1. 实现方案 + 框架选型

### 1.1 技术难点与选型

| 难点 | 选型 / 方案 | 理由 |
|------|------------|------|
| AR 平面检测与家具叠加 | **RealityKit + ARView**（`UIViewRepresentable` 嵌入 SwiftUI） | RealityKit 原生支持平面锚点、真实世界尺寸（米）、物理稳定与 `ModelEntity` 组合；比 SceneKit 更贴合"真实尺寸摆放"诉求，且模拟器可编译 |
| 声明式 UI | **SwiftUI** | 与四层分层解耦，View 仅消费 ViewModel（`ObservableObject`），便于毛玻璃/半透明卡片等现代风格 |
| 异步网络 | **URLSession + async/await**（`APIClient` actor/类封装） | 零依赖、Swift 6 并发友好；用 `async` 包装 `data(for:)` |
| 家具模型 | **运行时程序化生成**（`MeshResource.generateBox/cylinder` → `ModelEntity` 子实体） | 不依赖外部 USDZ，工程零缺失资源，保证可编译可运行；保留后续替换为 USDZ 的扩展点 |
| Siri 意图 | **App Intents 扩展 target + `INExtension`**（`IntentHandler`） | P0 仅 2 个自定义意图，提供 `donation` + `handle` 骨架 |
| 状态管理 | **Combine + `@Published`（`ObservableObject`）** | 系统框架，UI 层订阅业务层状态，依赖方向单向（UI → 业务 → 网络） |

### 1.2 四层职责边界与依赖方向

```
┌──────────────────────────────────────────────────────────┐
│  UI 层 (SwiftUI Views + ViewModels)                        │  ← 仅依赖 业务层
│  LaunchView / ScanView / FurnitureBottomPanel /            │
│  PropertiesPanel / ResultView  + *ViewModel               │
└───────────────┬──────────────────────────────────────────┘
                │ 调用
┌───────────────▼──────────────────────────────────────────┐
│  业务逻辑层 (Business)                                      │  ← 依赖 网络层
│  FurnitureCatalog / ARSessionManager / PlacementInteractor │
│  CaptureService / AIEnhanceService / *ViewModel           │
└───────────────┬──────────────────────────────────────────┘
                │ 调用
┌───────────────▼──────────────────────────────────────────┐
│  网络层 (Network)                                          │
│  APIClient (URLSession async/await, 可配置 baseURL/apiKey) │
│  AIEnhanceRequest / AIEnhanceResponse (Codable)            │
└──────────────────────────────────────────────────────────┘

Siri 意图处理层 (独立 target: decorateHelperIntents)
  IntentHandler ──handle──▶ App 侧 IntentHandling ──▶ 业务层/UI 层
```

**依赖铁律**：方向严格自上而下（UI → 业务 → 网络）；网络层与业务层**不 import SwiftUI**；Siri 扩展 target 仅依赖 `Intents`/`IntentsUI` 与共享的数据模型，**不依赖 UI 层**。

---

## 2. 文件列表及相对路径

工程根目录使用 `XcodeGen` 的 `project.yml` 生成 `.xcodeproj`，包含两个 target。
图标说明：`[App]` = decorateHelper、`[Intents]` = decorateHelperIntents、`[Shared]` = 两 target 共享文件（在 project.yml 中同时加入两 target 的 `sources`）。

```
decoratehelper/
├── project.yml                              # [Shared] XcodeGen 工程定义（两 target + 配置）
├── README.md
│
├── Sources/App/                             # ── [App] 主 App target ──
│   ├── DecorateHelperApp.swift             # @main 入口，装配根视图与依赖
│   ├── AppRootView.swift                   # 根导航（Launch → Scan → Result 流程路由）
│   └── DependencyContainer.swift           # 单例/环境对象装配（Catalog、ARSessionManager 等）
│
├── Sources/App/Network/                    # ── [App] 网络层 ──
│   ├── APIClient.swift                     # URLSession async/await 封装，mock/真实切换
│   └── Models/
│       ├── AIEnhanceRequest.swift          # Codable 上传请求
│       └── AIEnhanceResponse.swift         # Codable 返回（含默认 code/data/message）
│
├── Sources/App/Business/                   # ── [App] 业务逻辑层 ──
│   ├── Furniture/
│   │   ├── FurnitureItem.swift             # 数据模型 + 程序化 buildEntity() 元数据
│   │   ├── FurnitureType.swift             # 枚举：table / chair
│   │   ├── Dimensions.swift                # 真实尺寸(cm) → 米 转换
│   │   └── FurnitureCatalog.swift          # 内置目录（单例，含真实尺寸）
│   ├── AR/
│   │   ├── ARSessionManager.swift          # ARSession + 平面检测 + 高亮可视化 + 状态
│   │   └── PlacementInteractor.swift        # 拖拽/旋转/缩放手势 → Entity 变换
│   ├── Services/
│   │   ├── CaptureService.swift            # AR 场景截图（UIImage）
│   │   └── AIEnhanceService.swift          # 编排 CaptureService+APIClient，离线兜底
│   └── ViewModels/
│       ├── ScanViewModel.swift             # 扫描页状态（isScanning/planeCount）
│       ├── FurniturePanelViewModel.swift   # 底部家具选择状态
│       ├── PlacementViewModel.swift        # 选中项 + 交互状态
│       └── ResultViewModel.swift           # 结果页：效果图/保存/重试
│
├── Sources/App/UI/                         # ── [App] UI 层 ──
│   ├── Views/
│   │   ├── LaunchView.swift                # 启动引导页（毛玻璃卡片）
│   │   ├── ScanView.swift                  # AR 扫描主页面（组合 AR + 面板）
│   │   ├── ARViewRepresentable.swift       # ARView 的 UIViewRepresentable 桥接
│   │   ├── FurnitureBottomPanel.swift      # 底部家具选择面板
│   │   ├── PropertiesPanel.swift           # 属性调节面板（旋转/缩放数值）
│   │   └── ResultView.swift                # 结果页（AI 效果图 / 保存 / 重试）
│   ├── Components/
│   │   ├── GlassCard.swift                 # 毛玻璃半透明卡片封装
│   │   └── RoundedButton.swift             # 圆角主按钮
│   └── Design/
│       └── DesignTokens.swift              # 颜色/圆角/模糊/动效 设计 token
│
├── Sources/App/IntentsApp/                 # ── [App] Siri 意图（App 侧）──
│   └── IntentHandling.swift               # donation + 接收 Intents 扩展回调并驱动业务
│
├── Sources/App/Resources/                  # ── [App] 资源 ──
│   ├── Assets.xcassets/                    # 颜色集 / 应用图标
│   └── DecorateHelper.intentdefinition     # 2 个意图定义（生成类归属 Intents target）
│
├── Sources/Intents/                        # ── [Intents] Intents 扩展 target ──
│   ├── IntentHandler.swift                 # INExtension，路由 2 个意图
│   ├── PlaceFurnitureIntent.swift          # 生成类（由 intentdefinition 产出，target=Intents）
│   └── CapturePreviewIntent.swift          # 生成类（target=Intents）
│
├── Config/                                 # ── [Shared] 配置 ──
│   ├── App-Info.plist                      # [App] camera usage + AI_USE_MOCK + baseURL/apiKey key
│   └── Intents-Info.plist                  # [Intents] NSExtension 声明
│
└── docs/
    ├── system_design.md                    # 本文件
    ├── class-diagram.mermaid               # 类图
    └── sequence-diagram.mermaid            # 时序图
```

**Target 归属汇总表**

| Target | 包含目录 / 文件 |
|--------|----------------|
| `decorateHelper` (App) | `Sources/App/**`、`Config/App-Info.plist`、`Sources/App/Resources/**` |
| `decorateHelperIntents` (Intents) | `Sources/Intents/**`、`Config/Intents-Info.plist`、`DecorateHelper.intentdefinition`(生成类) |
| 共享 | `project.yml` |

---

## 3. 数据结构和接口（类图）

> 完整可渲染版见 `docs/class-diagram.mermaid`。下图为核心类型与依赖方向（Mermaid classDiagram）。

```mermaid
classDiagram
    direction LR

    %% ── 数据模型 ──
    class FurnitureType {
        <<enum>>
        table
        chair
    }

    class Dimensions {
        +Double widthCm
        +Double depthCm
        +Double heightCm
        +sizeInMeters() SIMD3~Double~
    }

    class FurnitureItem {
        +UUID id
        +FurnitureType type
        +String displayName
        +Dimensions dimensions
        +buildEntity() ModelEntity
    }
    FurnitureItem --> FurnitureType
    FurnitureItem --> Dimensions

    class FurnitureCatalog {
        -[FurnitureItem] items
        +static let shared
        +item(for FurnitureType) FurnitureItem
        +allTypes() [FurnitureType]
    }
    FurnitureCatalog --> FurnitureItem

    %% ── 网络层 ──
    class AIEnhanceRequest {
        +String style
        +Data imageBase64
    }
    class AIEnhanceResponse {
        +Int code
        +String message
        +Data imageData
    }
    class APIClient {
        -URLSession session
        +Config config
        +enhance(_ UIImage) async throws UIImage
        -uploadMock(_ UIImage) UIImage
        -uploadReal(_ UIImage) async throws UIImage
    }
    APIClient ..> AIEnhanceRequest : 编码
    APIClient ..> AIEnhanceResponse : 解码

    %% ── 业务层（AR / 交互 / 服务）──
    class ARSessionManager {
        <<ObservableObject>>
        +ARView arView
        +@Published Bool isScanning
        +@Published Int planeCount
        +start() void
        +pause() void
        +add(_ ModelEntity, at SIMD3~Double~) void
        +anchors() [ARAnchor]
    }

    class PlacementInteractor {
        <<@MainActor>>
        -ARView arView
        +attachGestures(to ModelEntity) void
        +translate(_ Entity, by SIMD3~Double~) void
        +rotate(_ Entity, by Float) void
        +scale(_ Entity, by Float) void
    }
    PlacementInteractor --> ARSessionManager : 读取 arView

    class CaptureService {
        <<@MainActor>>
        +capture(_ ARView) UIImage
    }
    class AIEnhanceService {
        <<ObservableObject>>
        -APIClient client
        -CaptureService capturer
        +enhancePreview(from ARView) async Result~UIImage, AppError~
    }
    AIEnhanceService --> APIClient
    AIEnhanceService --> CaptureService

    %% ── 错误统一类型 ──
    class AppError {
        <<enum Error>>
        network(Error)
        timeout
        offline
        decode(Error)
        unknown
    }

    %% ── UI 层 ViewModels ──
    class ScanViewModel {
        <<ObservableObject>>
        -ARSessionManager ar
        +@Published Bool isScanning
        +@Published Int planeCount
        +bind(_ ARSessionManager) void
    }
    ScanViewModel --> ARSessionManager

    class FurniturePanelViewModel {
        <<ObservableObject>>
        -FurnitureCatalog catalog
        +@Published [FurnitureType] types
        +select(_ FurnitureType) FurnitureItem
    }
    FurniturePanelViewModel --> FurnitureCatalog

    class PlacementViewModel {
        <<ObservableObject>>
        -PlacementInteractor interactor
        +@Published FurnitureItem? selected
        +place(_ FurnitureItem, at SIMD3~Double~) void
        +rotateSelected(by Float) void
        +scaleSelected(by Float) void
    }
    PlacementViewModel --> PlacementInteractor
    PlacementViewModel --> FurnitureItem

    class ResultViewModel {
        <<ObservableObject>>
        -AIEnhanceService ai
        +@Published UIImage? resultImage
        +@Published Bool isProcessing
        +generate(from ARView) async void
        +retry() async void
        +save() void
    }
    ResultViewModel --> AIEnhanceService

    %% ── Siri 意图层 ──
    class IntentHandler {
        <<INExtension>>
        +handler(for INIntent) Any
        +handle(PlaceFurnitureIntent) void
        +handle(CapturePreviewIntent) void
    }
    class PlaceFurnitureIntent {
        <<generated>>
        +furnitureType : String
    }
    class CapturePreviewIntent {
        <<generated>>
        +no params
    }
    IntentHandler ..> PlaceFurnitureIntent
    IntentHandler ..> CapturePreviewIntent

    class IntentHandling {
        +donatePlace(_ FurnitureType) void
        +donateCapture() void
        +onPlace(_ FurnitureType) void
        +onCapture() void
    }
    IntentHandling --> FurniturePanelViewModel : 触发选择
    IntentHandling --> CaptureService : 触发截图

    Note for AppError "跨层统一错误类型，UI 层据此提示"
```

**关键方法签名（工程师实现依据）**

```swift
// FurnitureItem.swift
struct FurnitureItem: Identifiable {
    let id: UUID
    let type: FurnitureType
    let displayName: String
    let dimensions: Dimensions
    /// 运行时程序化生成 ModelEntity（盒子+圆柱腿），真实尺寸来自 dimensions
    @MainActor func buildEntity() -> ModelEntity
}

// ARSessionManager.swift
@MainActor @Observable final class ARSessionManager {
    let arView: ARView
    var isScanning: Bool = true
    var planeCount: Int = 0
    func start()
    func pause()
    func add(_ entity: ModelEntity, at position: SIMD3<Float>)
    func planeAnchors() -> [ARPlaneAnchor]
}

// APIClient.swift
struct APIClientConfig {
    let baseURL: URL
    let apiKey: String
    let useMock: Bool   // 来自 Info.plist "AI_USE_MOCK"，默认 true
}
actor APIClient {
    let config: APIClientConfig
    func enhance(_ image: UIImage) async throws -> UIImage
}

// AIEnhanceService.swift
@MainActor @Observable final class AIEnhanceService {
    func enhancePreview(from arView: ARView) async -> Result<UIImage, AppError>
}
```

---

## 4. 程序调用流程（时序图）

> 完整可渲染版见 `docs/sequence-diagram.mermaid`。

### 4.1 主链路：扫描 → 选家具 → 放置 → 交互 → 拍照 → AI 出图 → 结果页

```mermaid
sequenceDiagram
    actor U as 用户
    participant SV as ScanView
    participant SVM as ScanViewModel
    participant AR as ARSessionManager
    participant FPV as FurniturePanelViewModel
    participant CAT as FurnitureCatalog
    participant PV as PlacementViewModel
    participant PI as PlacementInteractor
    participant RS as ResultViewModel
    participant AIS as AIEnhanceService
    participant CAP as CaptureService
    participant API as APIClient

    U->>SV: 进入扫描页
    SV->>SVM: bind(AR)
    SVM->>AR: start()
    AR-->>SVM: isScanning=true, planeCount 递增
    SVM-->>SV: 显示"正在检测平面" + 平面高亮

    U->>SV: 底部面板选"桌子"
    SV->>FPV: select(.table)
    FPV->>CAT: item(for:.table)
    CAT-->>FPV: FurnitureItem(120×60×75cm)
    FPV-->>SV: 高亮选中

    U->>SV: 点击平面放置
    SV->>PV: place(item, at planeCenter)
    PV->>AR: add(entity, at)
    AR-->>SV: 真实尺寸家具出现在平面

    U->>SV: 拖拽 / 单指旋转 / 双指捏合
    SV->>PI: attachGestures(entity)
    U->>PI: 手势事件
    PI->>AR: translate/rotate/scale(entity)
    AR-->>SV: 流畅更新

    U->>SV: 点击"拍照"
    SV->>CAP: capture(arView)
    CAP-->>SV: UIImage(含家具+实景)

    U->>SV: 点击"生成效果图"
    SV->>RS: generate(from arView)
    RS->>AIS: enhancePreview(from)
    AIS->>CAP: capture(arView)
    CAP-->>AIS: UIImage
    AIS->>API: enhance(image)
    alt useMock=true（默认）
        API-->>AIS: 原图作为效果图
    else useMock=false
        API-->>AIS: 网络返回效果图（失败→离线兜底原图）
    end
    AIS-->>RS: Result.success(UIImage) / .failure(AppError)
    RS-->>SV: 跳转 ResultView 展示
    U->>SV: 结果页 保存 / 重试
    SV->>RS: save() / retry()
```

### 4.2 Siri 意图触发链路（P0）

```mermaid
sequenceDiagram
    actor U as 用户
    participant S as Siri
    participant IH as IntentHandler(Intents target)
    participant IH2 as IntentHandling(App 侧)
    participant FPV as FurniturePanelViewModel
    participant AR as ARSessionManager
    participant CAP as CaptureService

    Note over U,S: "用 decorateHelper 放一张桌子"
    U->>S: 语音触发 PlaceFurnitureIntent
    S->>IH: handle(intent)
    IH->>IH2: onPlace(.table)
    IH2->>FPV: select(.table) → 驱动 UI 选中并放置
    FPV-->>S: 完成回执

    Note over U,S: "用 decorateHelper 拍张预览"
    U->>S: 语音触发 CapturePreviewIntent
    S->>IH: handle(intent)
    IH->>IH2: onCapture()
    IH2->>CAP: capture(arView)
    CAP-->>S: 截图完成回执
```

---

## 5. 任务列表（按实现顺序，含依赖与验收点）

> 粒度：每条任务工程师可一次性写完组内文件并编译通过（模拟器）。
> 依赖：除 T1 外，其余依赖 T1（基础设施已就位）。

### T1 · 工程脚手架与配置（XcodeGen + 双 target + 设计 token）
- **内容**：编写 `project.yml`（两个 target、iOS 17.0、部署配置）、两个 Info.plist（App 含 `NSCameraUsageDescription` + `AI_USE_MOCK`；Intents 含 `NSExtension`）、`Assets.xcassets`、`DesignTokens.swift`、`DependencyContainer.swift`、`DecorateHelperApp.swift`、`AppRootView.swift`。
- **涉及文件**：`project.yml`、`Config/App-Info.plist`、`Config/Intents-Info.plist`、`Sources/App/Resources/Assets.xcassets`、`Sources/App/UI/Design/DesignTokens.swift`、`Sources/App/DependencyContainer.swift`、`Sources/App/DecorateHelperApp.swift`、`Sources/App/AppRootView.swift`
- **依赖**：无
- **验收点**：`xcodegen generate` 成功；`xcodebuild -scheme decorateHelper -destination 'platform=iOS Simulator'` 空壳可编译；`AI_USE_MOCK` 可从 Info.plist 读出。

### T2 · 数据模型与家具目录（业务数据层）
- **内容**：`FurnitureType`、`Dimensions`（cm↔米）、`FurnitureItem`（含 `buildEntity()` 程序化生成桌子/椅子 `ModelEntity`：桌面 box + 4 圆柱腿 / 椅面 + 靠背 + 4 腿，真实尺寸）、`FurnitureCatalog`（单例，含桌子 120×60×75cm、椅子 45×45×90cm）、`AppError`、`AIEnhanceRequest`/`AIEnhanceResponse`（Codable，`{code,data,message}`）。
- **涉及文件**：`Sources/App/Business/Furniture/FurnitureItem.swift`、`FurnitureType.swift`、`Dimensions.swift`、`FurnitureCatalog.swift`、`Sources/App/Business/AppError.swift`、`Sources/App/Network/Models/AIEnhanceRequest.swift`、`Sources/App/Network/Models/AIEnhanceResponse.swift`
- **依赖**：T1
- **验收点**：`FurnitureCatalog.shared.item(for:.table)` 返回尺寸正确的 `FurnitureItem`；`buildEntity()` 在模拟器可编译（RealityKit API 面向 iOS 17）；Codable 可编解码样例 JSON。

### T3 · 网络层 APIClient（mock / 真实切换）
- **内容**：`APIClient`（actor，URLSession + async/await），读取 `APIClientConfig`（baseURL/apiKey/useMock 来自 Info.plist），`enhance(_:)` 在 `useMock` 时直接返回原图；真实模式构造 multipart 上传 + 超时（`URLSession.configuration.timeoutIntervalForRequest`）+ 错误映射为 `AppError`。
- **涉及文件**：`Sources/App/Network/APIClient.swift`
- **依赖**：T1, T2（依赖 `AIEnhanceRequest/Response`、`AppError`、UIImage）
- **验收点**：mock 模式返回原图；无网络/超时抛 `AppError.timeout/offline`；模拟器编译通过。

### T4 · AR 层（平面检测 + 可视化 + SwiftUI 桥接）
- **内容**：`ARSessionManager`（`@Observable`、`@MainActor`）：配置 `ARWorldTrackingConfiguration` 开启 `.planeDetection = [.horizontal, .vertical]`；`ARCoachingOverlay`/自定义高亮（为检测到的平面添加半透明 `ModelEntity` 网格或 `ARPlaneAnchor` 可视化）；`@Published isScanning / planeCount`；`ARViewRepresentable` 将 `ARView` 嵌入 SwiftUI。
- **涉及文件**：`Sources/App/Business/AR/ARSessionManager.swift`、`Sources/App/UI/Views/ARViewRepresentable.swift`、`Sources/App/UI/Views/LaunchView.swift`（引导页可先放此）
- **依赖**：T1, T2
- **验收点**：模拟器编译通过；`arView` 成功创建；`planeCount` 在检测到平面时更新；`ARViewRepresentable` 可在 SwiftUI 中预览。

### T5 · 放置与交互（PlacementInteractor + PlacementViewModel）
- **内容**：`PlacementInteractor`（`@MainActor`）：在 `ARView` 上为选中 `ModelEntity` 绑定 `DragGesture`/`RotateGesture`/`MagnifyGesture`（通过 `arView.installGestures` 或 `EntityGestureRecognizer`），实现 translate/rotate/scale；`PlacementViewModel` 管理 selected 项与 place/rotate/scale 动作。
- **涉及文件**：`Sources/App/Business/AR/PlacementInteractor.swift`、`Sources/App/Business/ViewModels/PlacementViewModel.swift`
- **依赖**：T2, T4
- **验收点**：程序化生成的家具可被手势流畅拖拽/旋转/缩放；变换实时反映到 `ARView`；模拟器编译通过。

### T6 · 拍照与 AI 出图服务（CaptureService + AIEnhanceService）
- **内容**：`CaptureService`（`@MainActor`）：用 `arView.snapshot(saveToHDR:false)` 或 `arView.render` 取 `UIImage`（含家具+实景）；`AIEnhanceService`：编排 `CaptureService` + `APIClient`，`enhancePreview(from:)` 返回 `Result<UIImage, AppError>`，失败时（离线/超时）兜底返回截图原图并标记 `isFallback`。
- **涉及文件**：`Sources/App/Business/Services/CaptureService.swift`、`Sources/App/Business/Services/AIEnhanceService.swift`
- **依赖**：T2, T3, T4
- **验收点**：mock 模式端到端返回原图；人为置 `useMock=false` 且断网时走兜底原图，不崩溃；模拟器编译通过。

### T7 · SwiftUI UI 层（主页面 + 面板 + 结果页 + 组件）
- **内容**：`ScanView`（组合 `ARViewRepresentable` + 状态提示"正在检测平面" + 底部面板 + 属性面板）、`FurnitureBottomPanel`（底部选择桌子/椅子）、`PropertiesPanel`（旋转/缩放数值显示）、`ResultView`（展示 AI 效果图、保存/重试按钮、兜底提示）、`GlassCard`/`RoundedButton` 毛玻璃组件。
- **涉及文件**：`Sources/App/UI/Views/ScanView.swift`、`FurnitureBottomPanel.swift`、`PropertiesPanel.swift`、`ResultView.swift`、`Sources/App/UI/Components/GlassCard.swift`、`RoundedButton.swift`
- **依赖**：T4, T5（视觉依赖 AR/交互产物；可先于 ViewModel 联调占位）
- **验收点**：各视图可在 SwiftUI 预览中渲染；毛玻璃/圆角/克制配色符合 `DesignTokens`；模拟器编译通过。

### T8 · ViewModels 联调与流程贯通
- **内容**：实现 `ScanViewModel`（`bind(ARSessionManager)` 暴露 isScanning/planeCount）、`FurniturePanelViewModel`（选家具）、`ResultViewModel`（generate/retry/save），并在 `AppRootView` 用 `@StateObject`/`Environment` 装配，贯通「扫描→选→放→交互→拍照→出图→结果」完整链路；接入 `IntentHandling` 的 App 侧回调点。
- **涉及文件**：`Sources/App/Business/ViewModels/ScanViewModel.swift`、`FurniturePanelViewModel.swift`、`ResultViewModel.swift`、`Sources/App/AppRootView.swift`（更新）、`Sources/App/DependencyContainer.swift`（更新）
- **依赖**：T5, T6, T7
- **验收点**：真机/模拟器跑通完整主链路（mock 模式无需密钥）；放置稳定、交互流畅；结果页可保存。

### T9 · Siri 意图骨架（Intents 扩展 + App 侧 donation/handle）
- **内容**：`DecorateHelper.intentdefinition`（定义 `PlaceFurnitureIntent`：参数 `furnitureType` 枚举 桌子/椅子；`CapturePreviewIntent`：无参数），生成类归属 Intents target；`IntentHandler`（`INExtension`）路由并 `handle` 两意图；`IntentHandling`（App 侧）`donate*` 与 `onPlace/onCapture` 驱动业务层；在业务流程关键节点调用 `donate`。
- **涉及文件**：`Sources/App/Resources/DecorateHelper.intentdefinition`、`Sources/Intents/IntentHandler.swift`、`Sources/Intents/PlaceFurnitureIntent.swift`、`Sources/Intents/CapturePreviewIntent.swift`、`Sources/App/IntentsApp/IntentHandling.swift`
- **依赖**：T2, T6, T8（意图动作需调用 catalog/捕获）
- **验收点**：Intents target 独立编译通过；`IntentHandler` 能解析两意图并返回 `.ready`/`.success`；App 侧 donation 不崩溃；模拟器下两 target 均能 build。

---

## 6. 依赖包列表（系统框架 + 配置）

**零第三方依赖**，仅系统框架：

| 框架 | 用途 | 使用 target |
|------|------|------------|
| SwiftUI | 声明式 UI | App |
| RealityKit | ARView / ModelEntity / MeshResource | App |
| ARKit | 平面检测配置（`ARWorldTrackingConfiguration`）、`ARPlaneAnchor` | App |
| Intents | 自定义意图（`INIntent`/`INExtension`） | App + Intents |
| IntentsUI | 意图界面（可选，P0 可不用） | Intents |
| Combine | `@Published` 响应式（若不用 `@Observable`） | App |
| UniformTypeIdentifiers | 保存图片到相册的类型声明 | App |
| Foundation | `URLSession` / `Codable` / `UIImage` 等 | App + Intents |

**XcodeGen `project.yml` 关键配置**

```yaml
name: decorateHelper
options:
  bundleIdPrefix: com.decoratehelper
  deploymentTarget:
    iOS: "17.0"
settings:
  base:
    SWIFT_VERSION: "6.0"
    GENERATE_INFOPLIST_FILE: false   # 使用自有 Info.plist
targets:
  decorateHelper:
    type: application
    platform: iOS
    sources:
      - path: Sources/App
      - path: Sources/App/Resources
      - path: Config/App-Info.plist
    dependencies:
      - target: decorateHelperIntents
  decorateHelperIntents:
    type: app-extension
    platform: iOS
    sources:
      - path: Sources/Intents
      - path: Config/Intents-Info.plist
      - path: Sources/App/Resources/DecorateHelper.intentdefinition
```

**Capabilities（P0）**
- App：`NSCameraUsageDescription`（Info.plist，必填，否则 AR 不可用）
- **不需要** Siri capability（P0 仅 Intents 扩展，未启用 SiriKit 捐赠的全局快捷指令授权；donation 在 iOS 17 仍可本地记录）
- Intents target：`NSExtension` → `IntentsService` 类型声明于 `Intents-Info.plist`

---

## 7. 共享知识（跨文件约定）

| 约定项 | 规范 |
|--------|------|
| **命名规范** | 类型大驼峰；协议 `xxxProtocol` 或 `xxxable`；ViewModel 后缀 `ViewModel`；服务后缀 `Service`/`Manager`；文件与公开类型同名；意图 `XxxIntent` |
| **@MainActor** | 所有涉及 `ARView`/`ModelEntity`/UIKit 的类型（`ARSessionManager`、`PlacementInteractor`、`CaptureService`、各 ViewModel）标注 `@MainActor`；`APIClient` 用 `actor` 保证异步隔离；跨线程回调统一 `await MainActor.run` |
| **统一错误类型** | `AppError`（`network/timeout/offline/decode/unknown`），UI 层据此显示兜底文案；网络层把 `URLError.timedOut`→`.timeout`、`URLError.notConnectedToInternet`→`.offline` |
| **mock/真实切换开关** | 开关名 **`AI_USE_MOCK`**（Info.plist `Boolean`，默认 `true`）；运行时可在 Settings 复写（读 `UserDefaults.standard` 优先）；`APIClientConfig.useMock` 初始化时合并两者 |
| **尺寸单位约定** | 外部元数据用 **cm**（`Dimensions` 的 widthCm/depthCm/heightCm）；内部 RealityKit 用 **米**，统一经 `Dimensions.sizeInMeters()`（cm/100）转换；UI 展示文案用 cm |
| **设计 token 命名** | 统一 `DesignTokens` 结构体：`DesignTokens.colors.background`、`DesignTokens.radius.card`、`DesignTokens.blur.glass`、`DesignTokens.animation.quick`；颜色走 `Assets.xcassets` 色集，代码只引用 token，不直接写 hex |
| **图片返回格式** | 网络/服务层统一以 `UIImage` 在内存传递；保存时用 `UniformTypeIdentifiers` 声明 PNG；mock 返回即 `CaptureService` 的原图 |
| **状态提示文案** | 扫描中固定文案「正在检测平面」；兜底文案「当前为离线预览（原图）」；统一从 `DesignTokens`/本地化字符串取 |
| **依赖注入** | 经 `DependencyContainer` 单例装配；View 通过 `.environmentObject` 或 `@StateObject` 获取 ViewModel，不直接 `new` 业务单例（除 `FurnitureCatalog.shared`） |

---

## 8. 待明确事项（需主理人/用户拍板）

1. **Siri capability 取舍**：P0 是否需要在 App 中开启 Siri 授权以让 donation 生效全局快捷指令？当前按"仅 Intents 扩展、不开 Siri capability"实现，若需语音直接唤起需补 capability。
2. **真实 AI 接口契约**：真实 `baseURL`、鉴权头（`Authorization: Bearer` 还是自定义）、请求体（multipart 还是 base64 JSON）、返回图格式（直接图片二进制还是 JSON 内 base64）待后端给出，当前 `AIEnhanceRequest/Response` 为占位结构。
3. **保存落点**：拍照/效果图"保存"是仅存相册（`Photos` 写权限），还是同时存 App 沙盒（P1 方案管理）？P0 先存相册。
4. **意图参数枚举扩展**：`furnitureType` 当前仅 桌子/椅子；若 P1 扩充家具库，枚举是否允许"任意字符串"回退？建议保持枚举 + `unknown` 分支。
5. **多家具并存（P1）**：P0 是否允许同一场景放多件（当前 `PlacementViewModel` 设计为支持多 Entity，但 UI 面板默认单选放置）；若严格 P0 单件，需明确限制。
6. **模拟器相机**：ARKit 在模拟器无真实摄像头，扫描页在模拟器仅验证编译与 UI；真机平面检测为最终验收，主理人编译校验以模拟器 `xcodebuild` 为准，是否符合预期请确认。

---

> 交付物文件：`docs/system_design.md`（本文）、`docs/class-diagram.mermaid`、`docs/sequence-diagram.mermaid`。
