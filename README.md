# decorateHelper · AR 室内装修预览助手

利用 **ARKit + RealityKit + AI** 在 iOS 上辅助室内装修设计的提前预览：打开 App 扫描房间 → 在检测到的平面（地面/墙面）上放置预设家具 → 旋转/缩放调整 → 拍照后经 AI 融合生成逼真效果图。

## 功能流程

1. **扫描空间**：进入后提示用户开启后置摄像头，对整个房间进行 AR 平面扫描。
2. **选择家具**：底部面板提供「桌子 / 椅子」等预设家具（程序化生成，无需外部 USDZ 资源）。
3. **放置与交互**：点击屏幕，家具沿射线落在命中的平面；支持拖拽移动、旋转、缩放。
4. **AI 出图**：点击「拍照生成」，对当前 AR 画面截图，调用 AI 接口将其融合为逼真效果图；接口不可用时自动兜底返回原始截图，保证流程可完成。
5. **保存**：效果图可一键保存到系统相册。

## 软件架构（四层）

| 层 | 目录 | 职责 |
|----|------|------|
| 网络层 | `Sources/App/Network` | `APIClient` 封装 AI 出图请求（mock / 真实切换）、错误映射。 |
| 业务逻辑层 | `Sources/App/Business` | AR 会话管理、平面可视化、家具数据模型与程序化生成、放置交互、拍照与 AI 编排、各 ViewModel。 |
| UI 层 | `Sources/App/UI` | SwiftUI 视图（扫描页、家具面板、属性面板、结果页）、设计令牌与玻璃拟态组件。 |
| Siri 意图处理层 | `Sources/Shared` + `Sources/Intents` | 纯代码定义 `PlaceFurnitureIntent` / `CapturePreviewIntent` 及其响应类；Intents 扩展处理意图（P0 为骨架，跨进程驱动 App 列入 P1）。 |

共享意图定义（`Sources/Shared`）同时编译进 **App** 与 **Intents** 两个 target，避免脆弱的 `.intentdefinition`。

## 技术栈

- Swift 6 · SwiftUI · RealityKit · ARKit · Intents / IntentsUI
- 状态管理使用 `@Observable`（Observation 框架），**不使用** `ObservableObject`/`@Published`
- **零第三方依赖**，仅使用系统框架
- 部署目标 iOS 17.0

## 目录结构

```
decorateHelper/
├── generate_xcodeproj.rb        # 用 Ruby+xcodeproj 生成 Xcode 工程（无需 XcodeGen）
├── Config/                      # App / Intents 的 Info.plist
├── Sources/
│   ├── App/                     # 主 App（网络层 / 业务层 / UI 层）
│   ├── Intents/                 # Siri 意图处理扩展
│   └── Shared/                  # 跨 target 的意图与响应定义
├── Tests/                       # 单元测试（Dimensions / FurnitureCatalog / APIClient）
└── docs/                        # 架构设计、类图、时序图
```

## 构建与运行

> 本工程使用 `generate_xcodeproj.rb` 生成 `decorateHelper.xcodeproj`（XcodeGen 在部分环境不可用，故采用 Ruby `xcodeproj`）。

1. 生成工程（已生成可跳过）：
   ```bash
   ruby generate_xcodeproj.rb
   ```
2. 用 Xcode 打开 `decorateHelper.xcodeproj`。
3. 选择 **真机** 设备（ARKit 需真实摄像头，模拟器对 AR 支持有限）。
4. 配置签名：Targets `decorateHelper` 与 `decorateHelperIntents` 均设置 Team / Bundle Identifier（`com.decoratehelper` 与 `com.decoratehelper.intents`）。
5. `⌘R` 运行到真机。

### 命令行编译校验（CI / 无头环境）

```bash
xcodebuild -project decorateHelper.xcodeproj -scheme decorateHelper \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## AI 出图配置

在 `Config/App-Info.plist` 中：

- `AI_USE_MOCK`（默认 `true`）：mock 模式直接返回原始截图，无需任何后端即可跑通全流程。
- `AIEndpointBaseURL` / `AIEndpointAPIKey`：填入真实 AI 接口地址与鉴权密钥后，置 `AI_USE_MOCK=false` 即走真实网络请求（multipart POST，Bearer 鉴权，30s 超时，超时/离线映射为友好错误并兜底）。

## 单元测试

```bash
xcodebuild test -project decorateHelper.xcodeproj -scheme decorateHelper \
  -configuration Debug -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

覆盖：尺寸换算（`Dimensions`）、家具目录与实体生成（`FurnitureCatalog`）、`APIClient` mock 返回。

## 当前范围（P0）与后续

- **P0**：扫描、放置、基础交互、拍照出图（含兜底）、Siri 意图骨架、单元自测。
- **P1+**：Siri 跨进程驱动 App（需 App Group）、更多家具与材质、真实 AI 后端接入与风格参数、平面尺寸实时重建、撤销/重做。
