# 实时测速（原生 GPS 速度表）— 调查与方案

日期：2026-12-06。状态：只调查+本地草稿，未接线、未推送、未构建、未真机验。
用户定名：「实时测速」（入口标题和页面标题都用这个名字）。
入口图标：用户指定灰色圆角方 + 白色速度表盘，已按惯例切图存
`web/seticon-speedometer.b64`（192×192 PNG 的 base64，与其他 seticon-*.b64
同规；构建时解码为 `SetIconSpeedometer.png`，用法
`SetIcon(name: "SetIconSpeedometer")`）。原图未重绘、未改图案。

## 1. 现状

- 城轨通现在**没有测速页**（app/*.swift 里 speed 只有车型「设计速度」等
  无关命中）。工具箱现有 3 个条目：设计工具（MainSign 离线包）、RMP、
  Central Go 设计工作室（SettingsViews.swift:1760 ToolboxView）。
- 定位权限已有完整一套，测速页直接复用，不要新申请流程：
  - Info.plist 已有 NSLocationWhenInUseUsageDescription：
    「用于查找离你最近的地铁站，并将其设为出发站。」
  - 首次启动在开屏后请求一次（AppDelegate.requestFirstLaunchLocation，
    26E127 fix 8，UserDefaults `metro-locAsked` 记账，iOS 本身每安装只弹一次）。
  - 附近车站走 AppDelegate.requestNearbyLocation（desiredAccuracy
    HundredMeters，一次性 requestLocation）；设置页有定位行
    （PrivacyGate / requestLocationPermission，只报告状态或在
    notDetermined 时触发系统弹窗）。
  - 测速页只需：查 authorizationStatus，notDetermined 时调
    requestWhenInUseAuthorization（与首启共用同一次系统弹窗机会），
    denied/restricted 时显示已有文案 loc.perm（去系统设置开启）。
  - 建议把 Info.plist 定位文案扩一句覆盖测速，如
    「用于查找离你最近的地铁站、设为出发站，以及实时测速。」
    （改文案不影响已授权用户，系统不重复弹窗。）
- 坐标系注意：AppDelegate 已有 deviceCoordToWGS84（CoreLocation 在大陆
  返回 GCJ-02，站数据是 WGS-84，附近车站距离靠它校正）。测速页显示
  经纬度若要与站数据口径一致，同样过一遍该函数；速度本身不受影响。

## 2. 放哪

**推荐：工具箱新增条目「实时测速」**（ToolboxView 加一行 NavigationLink，
图标 SetIconSpeedometer）。理由：
- 工具箱就是放工具类功能的地方（设计工具/RMP/CGo 工作室同列）；
- 底栏 5 个 tab 已满且乘车 tab 是路线规划，不适合塞测速；
- 设置主页有「不要上下滑动、一屏放下」的既有约束，不能再加行；
- 测速是乘车途中用的工具，进工具箱两级可达，足够。

页面样式按 RailGo 截图结构（大号速度 + 经纬度/海拔/半球/定位方式卡片），
用原生 SwiftUI Apple UI（SDK 27.2）。**不要照抄 RailGo 的推荐广告文案**
（「推荐您使用 RailVelo…进群」那段不要），底部只放一句
「定位服务由系统提供，测速信息仅供参考」即可。

## 3. 实现方案（草稿已落盘）

草稿代码：`app/SpeedometerView.swift`（完整可编译草稿，未加入
build.sh 的 SWIFT_SOURCES、未加路由，所以现在不参与构建）。

- SpeedometerStore（ObservableObject + CLLocationManagerDelegate）：
  - desiredAccuracy = kCLLocationAccuracyBestForNavigation
  - distanceFilter = kCLDistanceFilterNone（速度需要连续更新）
  - activityType = .otherNavigation，pausesLocationUpdatesAutomatically = false
  - 页面 onAppear start、onDisappear stop（离开即停，省电；只前台更新，
    不需要后台定位权限）
- 速度过滤（针对 RailGo H5 的教训：静止显示 182 km/h 是 uni-h5 把
  海拔当速度，原生 CLLocation.speed 没这个坑，但仍要防抖）：
  - loc.speed < 0（无效）→ 0
  - speed < 0.5 m/s（约 1.8 km/h）→ 0，站台静止不跳数
  - 最近 3 个样本取中位数平滑，防单点尖峰
  - timestamp 超过 5 秒的缓存定位丢弃
- 精度徽章（RailGo 截图右上角「低」）：用 horizontalAccuracy 真值分档
  （≤10m 高 / ≤30m 中 / 其余低），不是编造。
- **卫星数：iOS 公开 API 拿不到，不要编造。**草稿里该格已换成
  「定位精度」（horizontalAccuracy 米数，真实数据且更有用）；
  若用户坚持要卫星数格，只能显示「—」。
- 海拔：verticalAccuracy < 0 时显示「—」；航向 course 可选显示。

### 接线清单（正式做时按此改，本次未动）

1. `build.sh`：SWIFT_SOURCES 加入 `app/SpeedometerView.swift`；
   图标解码段加一行（照 seticon-cgostudio 的写法）：
   `web/seticon-speedometer.b64` → `SetIconSpeedometer.png`。
2. `app/SettingsHosting.swift`：SettingsRoute 加 `case speedometer`，
   navigationDestination 加 `case .speedometer: SpeedometerView()`。
3. `app/SettingsViews.swift`：ToolboxView 加一行
   NavigationLink(value: .speedometer) + SetIcon("SetIconSpeedometer")
   + 标题 key。
4. `app/SettingsStrings.swift`：新增三语 key（简/繁/英）：
   speed.title 实时测速 / speed.yourSpeed 您的速度 / speed.lng 经度 /
   speed.lat 纬度 / speed.alt 海拔 / speed.hemi 半球 /
   speed.acc 定位精度 / speed.provider 定位方式 / speed.system 系统定位 /
   speed.locating 正在定位… / speed.note 定位服务由系统提供，测速信息仅供参考。
   （草稿里暂用中文硬编码，接线时换成 store.t。）
5. `app/Info.plist`：定位文案扩一句（见 §1，可选）。
6. 隐私页/权限行不用改（定位行已存在，文案 privacy.perm.locDesc
   若提到用途可顺手补「实时测速」）。

与同批其他项（确定的班次/末班逐段/到达倒推/步行取舍/出站标注/跨线）
无冲突：测速页独立，不碰路由引擎与时刻表数据；唯一共享的是定位权限，
已按现有流程复用。

## 4. 未验

- 未构建、未真机验。真机要验：静止显示 0、乘车时速度跟随、
  地下无 GPS 时显示「正在定位/低精度」而非假数、拒绝权限时的提示、
  离开页面定位即停（状态栏定位箭头消失）。
- 地铁地下段 GPS 本就无信号，速度会停在最后值或归零，属系统限制，
  页面文案已用「仅供参考」兜底。
