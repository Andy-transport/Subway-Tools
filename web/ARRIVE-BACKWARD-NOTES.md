# 把"几点到"算清楚 — 调查结论（2026-12-06，未实现，未构建，未真机验）

用户第四张说明图三项：01 到达倒推、02 灵活班次选择、03 自定义路线。
与房-9跨线免换乘、末班车逐段检查、确定的班次同批（「一批做完」）。

## 01 到达倒推 — 现状：UI 有四种模式，"到达"只是减估算总时长

- 搜索条件页 `app/SearchConditionsViewController.swift` 已有
  UISegmentedControl 四段：出发 / 到达 / 首班车 / 末班车
  （modeKeys = depart/arrive/first/last），带 UIDatePicker
  日期+时间（首/末班只选日期），完成回传 {mode,date,time,payment}。
  与图中模式切换一致，**UI 不用重做**。
- `TransferView.applySearchConditions`（约 L622）：arrive 模式存
  arriveTarget 后 doSearch；`applyArriveTarget`（L654）=
  **目标到达时刻 − 路线估算总分钟（r.minutes = stops×2 + 换乘×5）**
  → departTime，再正向重搜。不是逐段反向查时刻表：倒推出的
  "最晚 07:42 上车"没有对齐任何一班真实列车，换乘段的等待
  时间也只是固定 5 分钟估算。图里要的是按班次倒推的最晚
  上车班次（08:30 到 → 07:42 那班车），现实现给不出。
- first/last 模式 `applyFirstLast`（L665）：departTime =
  首段上车站的首/末班时刻（firstLastAt，只看首段方向），
  其余段仍按 stops×2 估算推进。web/template.html 有同名
  镜像逻辑（applyArriveTarget 约 L13438），两边要同步改。

## 02 灵活班次选择 — 现状：改出发时刻只平移估算，不按班次重算

- 引擎 `TransferEngine.findRoutes`（L568）：寻路不查时刻表，
  r.depart = departBase()，r.arrive = depart + r.minutes
  （L612-613）。改出发时间只是整体平移，段时长恒为
  stops×2+5，**换乘段不会因为错过一班车而多等一个间隔**，
  更没有"选下一班车、后面全部重算"的入口。
- 路线详情里已有的"改"操作是改换乘站
  （`toggleEditTransfer`/`editedRoute`，TransferLabels L973），
  与班次无关；没有其他班次列表（那是「确定的班次」那项的
  需求，两项共用同一套逐班解析）。
- 已有的班次级能力：`nextTrainEstimate`（TransferLabels L769，
  北京走 fullTimetable 真发车、其他城市首/末班网格）和
  `routeFirstLastFlags`（L904，逐段上车时刻估算后查下一班
  是否首/末班）。这是全 App 唯一"按班次"的地方，只用于
  标记，不参与路线时间计算——逐班锚定引擎的种子就在这里。

## 03 自定义路线 — 现状：覆盖大半，缺环线方向和换乘页入口

已有三条链，能力重叠但入口分散：

1. **备忘录站名链**（NotesView.searchTrip L638）：链式指定
   站名，线号前缀 = 该腿的到达线（首站号 = 首腿出发线），
   落到引擎 fromLineKey/toLineKey 钉线（findRoute 的
   fromLine/toLine 参数，pinMatch 标记），逐腿取最近路线
   再 merge。图中「五棵松 →1号线→ 军事博物馆 →9号线→
   国家图书馆 →4号线→ 中关村」在备忘录里写成
   `1五棵松-1军事博物馆-9国家图书馆-4中关村` 即等价
   （站前号=到达线）。换乘站由链中站名指定。
2. **规划完整行程**（AppIntents PlanViaRouteIntent L2060 +
   TransferView.doViaSearch L541）：Siri/深链入口，只指定
   途径站，不指定线（每腿取最近路线）。与备忘录共用
   mergeLegs 思路（TransferView.mergeLegs L586）。
3. **换乘页钉线**（pinLine L362：点站字段徽章锁定首/末段
   线）+ **改换乘站**（transferAlternatives/editedRoute）：
   只钉首末段线、只改单个换乘站，不是整链指定。

缺口（对照图03）：
- **环线方向不可指定**：钉的是线键，不是方向。环线
  （2/10 号线等）方向由 Dijkstra 站数自动决定，segRingDirection
  （TransferLabels L546）只用于显示/首末班判定，没有任何
  入口让用户选内环/外环。图中"环线方向自己决定"目前做不到。
- 换乘页没有链式指定 UI（备忘录有，但用户要在换乘页
  查询区里指定）；图中查询区是链式展示 + 模式切换同屏。
- 指定线路的语义是"该腿到达线"，腿内若需两次换乘，
  中间线仍由引擎选——与图中逐段标线一致（链中每站
  即换乘站），够用。

## 数据与算法：倒推能不能真做

- 北京：能。fullTimetable（bj-full.json，TransferData
  FullDirTimes L266）有逐班发车分钟 + 区间车终点
  （tw/te 发车分钟→本车终点映射、sw/se 区间车子集；
  覆盖细节见同批 app/NATIVE_ROUTE_TRAINS_NOTES.md §2.1：
  486/926 个方向带终点映射）。**没有车次 ID**，某班在
  下车站的到达分钟查不到——到达 = 发车 + 站数×2 模型
  运行时间（与「确定的班次」方案同口径，序号配对方案
  待灰圈复查后评估）。反向倒推算法：从末段下车站出发，
  找"发车+模型运行 ≤ 目标"的最晚一班，减换乘步行
  （bjTransferTimes 逐对 → walkMinutesAt → 5 分钟兜底，
  与 LASTTRAIN-SEGMENT-NOTES 同一口径），逐段向前找
  最晚可接续班次，直到首段上车站 = 最晚出发班次。
  跨线车段（房-9）按 bj-through-fs9 班次表当一段查
  （数据待补，见 NOTES-fs9-through.md）。
- 其他城市：只有首末班（timetable/<city>.json
  TimetableDir first/last），上海另有官方间隔表
  sh-headway。倒推只能做"目标 − 估算总时长"并标预计，
  或按间隔网格反推近似班次并标预估——不能冒充确定班次
  （与现行 tt.nextNote 标注口径一致）。
- 引擎现状约束：findRoute 是无时刻的 (station,line)
  Dijkstra，改成时刻相关寻路（time-dependent）是六项
  共用的大改动；更稳的做法是**寻路不变、寻路后逐段
  班次解析**：路线结构（站序/线序）照旧由 Dijkstra 给，
  时间全部由逐段班次链推算（正向：给定出发时刻逐段
  选下一班；反向：给定到达时刻逐段选最晚班）。六项
  （跨线免换乘的命中判定、末班逐段、确定的班次显示、
  到达倒推、灵活班次重算、自定义链的逐腿时刻）共用
  这一次解析，避免六处各算一遍 stops×2。

## 实现方案（草稿，未动代码）

共用基础（先做，其余五项都挂在它上面）：
- TransferLabels.swift 新增逐段班次锚定
  `anchoredLegs(route, anchor: .depart(Date) | .arrive(Date))`
  ——即同批「确定的班次」方案的 anchoredLegs
  （app/NATIVE_ROUTE_TRAINS_NOTES.md §3.1），本项只给它
  加反向锚点，不另起函数。正向 = 逐段取 ≥可到达时刻的
  第一班；反向 = 逐段取"发车+模型运行 ≤ 目标"的最晚班。
  每段四要素（发车/到达/方向/本车终点）+ estimated 标记；
  北京走 fullTimetable（到达 = 发车+站数×2 模型值），
  非北京走首/末班+间隔网格并标 estimated。
  nextTrainEstimate/fullNext 的现有逻辑并入（已处理
  04:00 服务日滚动，见 NativeTabData fullServiceContext）。
  template.html 不加载 bj-full（同批笔记 §1.2 已核），
  网页轨镜像需先补加载，可后置。

01 到达倒推：
- applyArriveTarget 改为：先正向寻路得路线结构，再
  anchoredLegs(anchor: .arrive(目标时刻)) 反向逐段选
  最晚班次，首段发车 = 最晚出发；结果卡片显示
  「最晚 07:42 上车 · 08:30 前到达」。选不到（早于首班）
  时提示改乘首班车并给出实际到达。SearchConditions 页
  不动（四种模式已齐）。首/末班模式顺带改为：depart =
  首段首班/末班的真班次时刻（firstLastAt 已有），后续段
  由 anchoredLegs 正向接续（末班模式下接不上 = 与
  末班逐段检查同一警告）。

02 灵活班次：
- 路线详情每段加「其他班次」展开（与确定的班次同 UI，
  同批笔记 §3.1 第 4 条已含选班联动）：点选某段的另一
  班车 → 该段发车时刻变更 → 其后所有段重新 anchoredLegs
  正向接续 → 总到达重算（08:01→08:04 出发、08:45→08:51
  到达即此路径）。状态只存 (段索引 → 选定发车分钟)，
  重算纯函数，不动寻路。

03 自定义路线：
- 换乘页查询区加链式指定入口：复用备忘录的链解析
  （parsedChain/validatedNames 的线号前缀语义）与
  doViaSearch 逐腿规划，UI 做成图中的链式胶囊
  （站 →线徽章→ 站 …）。不新建第二套链格式。
- 环线方向：在钉线基础上加方向钉（内环/外环），引擎
  findRoute 邻接展开时对环线段按 segRingDirection
  过滤反向边；备忘录链语法可扩展为线号后加环向标记
  （如 10内/10外，待用户定写法）。这是三项里唯一要
  动寻路本体的改动。

改动文件清单：app/TransferLabels.swift（anchoredLegs
正反双向 + nextTrainEstimate 并入）、app/TransferView.swift
（applyArriveTarget/applyFirstLast 改走解析、详情其他
班次、链式指定入口）、app/TransferEngine.swift（仅环线
方向过滤）、app/NotesView.swift（链解析抽共用、环向
标记）、app/SettingsStrings.swift（新文案三语）、
web/template.html（镜像）。数据文件不动（北京字段齐全；
房-9跨线班次表仍待补，倒推/灵活班次在 FS↔9 段先按
郭公庄换乘算，班次表补齐后自动走直通段）。

状态：仅调查+方案，未改代码、未构建、未真机验。
等与前三项同批实施；建议实施顺序：anchoredLegs →
确定的班次/末班逐段 → 到达倒推/灵活班次 → 跨线命中
判定接入 → 自定义路线环向钉。同批笔记索引：
web/timetable/NOTES-fs9-through.md（房-9）、
web/LASTTRAIN-SEGMENT-NOTES.md（末班逐段）、
app/NATIVE_ROUTE_TRAINS_NOTES.md（确定的班次）、
本文件（到达倒推/灵活班次/自定义路线）。
