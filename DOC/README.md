# 文档导航

欢迎阅读 DecorateHelper（装修助手）项目文档。本文档中心负责说明「项目结构」「产品定义」与「技术架构」，帮助新成员快速建立全局认知。

## 文档地图

| 文档 | 视角 | 内容 |
| --- | --- | --- |
| [产品文档 PRODUCT.md](product/PRODUCT.md) | 产品 | 产品定位、目标用户、功能清单、用户旅程、家具目录、AI 能力、路线图 |
| [架构设计 ARCHITECTURE.md](architecture/ARCHITECTURE.md) | 工程 | 分层架构、单一数据源、模块职责、数据流、关键流程、构建系统 |
| [类图 class-diagram.mermaid](architecture/class-diagram.mermaid) | 工程 | 核心类型与依赖关系 |
| [时序图 sequence-diagram.mermaid](architecture/sequence-diagram.mermaid) | 工程 | 放置家具 / 拍照出图 / 模型下载 主流程 |

## 项目一句话

**DecorateHelper** 是一款基于 ARKit + RealityKit 的 iOS 装修预览 App：打开摄像头扫描房间，把 12 种真实比例的虚拟家具摆进真实空间，配合自动阴影与半透明地面获得「所见即所得」的摆放体验，并用端侧多模态 AI 把草模还原成逼真效果图。

## 技术栈

- **语言 / 框架**：Swift 6 / SwiftUI，iOS 26+
- **空间能力**：ARKit（平面检测、LiDAR 网格重建）、RealityKit（场景渲染、自动接触阴影）
- **AI**：端侧多模态模型（通义千问 Qwen2.5-VL 量化版，可离线推理）+ 云端兜底
- **架构范式**：Observation（`@Observable` / `@MainActor`）单一数据源 + 协调器模式
- **工程化**：Ruby 脚本 `generate_xcodeproj.rb` 自动收集源文件生成 Xcode 工程

## 目录结构总览

```text
decoratehelper/
├── Config/App-Info.plist        # 隐私描述、Siri 意图类型、API 配置占位
├── Sources/App/
│   ├── DecorateHelperApp.swift  # @main 入口，接入 Siri 意图
│   ├── AppRootView.swift        # 根路由：引导页浮层 + 扫描主页
│   ├── DependencyContainer.swift# 共享服务装配（网络/拍照/端侧模型）
│   ├── Business/
│   │   ├── AR/                   # FurnitureStore（状态） + ARSessionManager（渲染）
│   │   ├── Coordination/         # ScanCoordinator（UI↔状态↔渲染 协调）
│   │   ├── Furniture/            # 家具领域：类型/目录/建模/已放置实例
│   │   ├── Services/             # 端侧模型、下载、AI 出图编排
│   │   ├── ViewModels/           # Placement / Panel / Result 视图模型
│   │   ├── Intents/              # Siri 快捷指令处理
│   │   └── AppSettings.swift     # 全局持久化设置
│   ├── UI/
│   │   ├── Views/                # 引导页/扫描页/结果页/底部面板/属性面板
│   │   ├── Components/           # 复用组件（玻璃卡、按钮、模型状态卡）
│   │   └── Design/               # 设计令牌（配色/字体）
│   └── Network/                  # APIClient / 云端增强接口
│   └── IntentsApp/               # .intentdefinition 生成的意图定义
├── docs/                         # 本文档中心
├── Tests/                        # 单元测试
├── generate_xcodeproj.rb         # Xcode 工程生成脚本
└── README.md      # 项目说明（中英）
```

> 详细模块职责与数据流，请阅读 [架构设计](architecture/ARCHITECTURE.md)；产品功能与用户旅程，请阅读 [产品文档](product/PRODUCT.md)。
