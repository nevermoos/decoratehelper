# DecorateHelper · 装修助手

在同一个 AR 房间里看窗户日照、试摆真实比例家具，再拍一张布局预览。原 Sunlight Calculator 的太阳位置计算、四角标定、真北对齐和 AR 光斑合并到了装修助手。两个工具共用相机、地面坐标和当前房间状态。

<img src="images/room-studio.png" alt="装修助手首页，提供房间与日照扫描、家具摆放和日照示例" width="270"> <img src="images/sunlight-demo.png" alt="深圳南向窗的示例光斑、方位、高度、投影面积与日期时间滑杆" width="270">

以上是 iPhone 18 Pro 模拟器中的实际界面。日照示例可直接运行，实景扫描需要支持 ARKit 的 iPhone 或 iPad。

## 使用流程

1. **扫描房间与日照**。允许相机和定位，缓慢环视，等地板和窗户所在的墙被识别。LiDAR 设备可从带分类的网格提取地面，其余设备使用平面检测。
2. **标定窗户**。从房间内，沿同一面墙上的窗框边缘依次点选四角。可撤销、重画或确认。地面罗盘标出南北。
3. **查看日照**。调年份、日期和当地时间，查看太阳高度、方位、光束和地面投影面积。切换到「家具」后，仍可查看同一房间的光斑，试摆、拖动、旋转或缩放家具。
4. **拍摄预览**。截图保留家具与光斑，并隐藏选框、罗盘和扫描辅助面。可比较原图与本地调色，或保存到相册。
5. **下一个房间**。确认后清除当前房间的家具、窗角和 AR 锚点。也可以只清除家具，保留窗户标定。

首页的「直接摆家具」不需要定位。若已在未对齐真北的房间摆放家具，再开启日照时会先询问是否重新扫描。建议先开启「扫描房间与日照」，再开始布局。系统快捷指令可以选择家具、打开拍照预览，也可以用年积日、小时、分钟和可选窗名打开日照。

## 工程设计

- **一个 AR 世界，两种工具。** [ARSessionManager](Sources/App/Business/AR/ARSessionManager.swift) 管理追踪、平面和锚点，[ScanCoordinator](Sources/App/Business/Coordination/ScanCoordinator.swift) 负责模式切换与跨页状态。家具变换由 [FurnitureStore](Sources/App/Business/AR/FurnitureStore.swift) 持有，RealityKit 从该状态渲染。
- **太阳位置、窗口和投影可独立测试。** [日照计算](Sources/App/Business/Sunlight/ComputeSunlightUseCase.swift) 将当地日期时间换算为太阳高度和方位，再把窗框沿平行光线投到地面。日照示例使用同一套计算。 [NOAA 太阳位置参考](https://gml.noaa.gov/grad/solcalc/calcdetails.html)
- **定位为日照按需开启。** ARKit 真北坐标用于房间分析，定位失败可重试。截图与本地调色在设备上执行。配置 HTTPS 增强服务后，只有用户在预览页确认上传，才会发送所选室内截图。 [Apple 的 ARKit 真北坐标定义](https://developer.apple.com/documentation/arkit/arconfiguration/worldalignment-swift.enum/gravityandheading)

地面结果是无遮挡、无限水平地板上的直射投影估算。窗外遮挡、天气、反射和房间边界不参与计算。面积不是光照强度。

## 开发与验证

打开 `decorateHelper.xcodeproj`，选择 `decorateHelper` scheme。验证环境为 Xcode 27.3、iOS 27.3 模拟器，部署目标为 iOS 17。真机使用自己的签名 Team。

```sh
xcodebuild -project decorateHelper.xcodeproj -scheme decorateHelper \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

24 项单元测试和 2 项 UI 测试已通过。UI 测试覆盖示例流程、白天到夜间的光斑变化和模拟器降级。真机验收步骤见[验证清单](DOC/README.md)。新增源文件后可在安装 `xcodeproj` Ruby gem 的环境中运行 `ruby generate_xcodeproj.rb` 更新工程。

[架构与数据流](DOC/architecture/ARCHITECTURE.md) · [产品流程](DOC/product/PRODUCT.md)
