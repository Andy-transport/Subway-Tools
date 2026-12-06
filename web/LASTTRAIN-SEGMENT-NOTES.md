# 末班车逐段检查 — 调查结论（2026-12-06，未实现，未构建，未真机验）

用户要求（说明图「首末班」）：「一段赶上了，不代表整条路线都赶上——换乘后的下一班末班车，也要一起检查」。与房-9跨线车免换乘、确定的班次三项「一批做完」。

## 现状：检查逻辑在哪、查几段

Swift 侧在 `app/TransferLabels.swift`（TransferEngine 本身不碰时刻表，只算 stops×2+换乘×5 的估算分钟）：

- `segOperatingAt(seg, tMin)`（约 L476）：只看上车站该线该方向的**首/末班窗口**（tMin 是否在 first~last 之间）。方向判定只要求终点在上车站前方，**不要求列车开到下车站**（区间车终点在段内也算"在运营"）。
- `routeOperable(r)`（L489）/ `routeOperableStrict(r)`（L581）：**逐段迭代**，elapsed = 每段 stops×2 分钟 + 换乘固定 5 分钟（虚拟换乘段用 walkMinutesAt 真实步行分钟），逐段做窗口检查。Strict 版对环线用 segRingDirection 判内环/外环；非 Strict 版环线一律算运营（已知限制，代码注释明说）。
- `routeOpWarning(r)`（L508）：**只查 segments[0]**，返回「首班还没开/末班已过」文案。这是路线卡片和详情上 ⚠ 提示的唯一来源（TransferView.swift L2058/L2316/L2627 三处）——**换乘后段赶不上末班车时卡片上没有任何提示**，正是用户图里说的问题。
- 检查结果的用途只有"全有或全无"门控：`noOperableRouteStrict`（全部路线都不可乘才显示「线路不在运营时间，无法出行」并禁用搜索，TransferView L451-481/L514）；途径链搜索 doViaSearch 用 strict 版过滤每条腿（L567）。**单条不可乘的路线仍会出现在结果列表里**，不标红、不降权。

web/template.html 有一份镜像逻辑（routeOpWarning L13280、segOperatingAt L13320、routeOperable L13353），同样只查首段出警告。

具体例子（bj-full.json 工作日数据核实）：苏庄→白石桥南，FS 往东管头南末班 22:22（1342）从苏庄发，约 22 分钟到郭公庄 ≈22:44；9 号线郭公庄往国家图书馆末班 22:39（1359）。赶上 FS 末班也赶不上 9 号线末班。现逻辑：routeOperableStrict 用 stops×2=20 分钟+5 分钟换乘估算到 22:47 > 22:39，能判不可乘（但只影响全无门控）；routeOpWarning 只查 FS 首段（在窗口内）→ **卡片无警告，路线照常推荐**。

估算误差方向危险的一面：stops×2 对长段偏乐观（如上例真实 22 分钟 vs 估算 20 分钟），站内换乘一律 5 分钟（bjTransferTimes 有逐对真实分钟，未用于此检查），可能把实际赶不上的路线判成可乘。

## 数据够不够逐段真查

- 北京：够。`fullTimetable`（bj-full.json，TransferData.swift FullDirTimes）有全天逐班发车分钟 + 区间车终点（terminusWeekday/Weekend、short 集合），可做"到达换乘站时刻 ≤ 下一段某班发车且该班终点 ≥ 下车站"的真检查；运行时间可由同班次在两站的发车分钟差推出。换乘步行：bjTransferTimes 逐对 {min, dist}（北京）、transfers.json walkMin（虚拟换乘）。
- 其他城市：只有首末班（timetable/<city>.json 的 TimetableDir first/last），上海另有官方间隔表 sh-headway。只能做窗口检查 + 估算到达，必须标"预计"，不能冒充确定班次。
- 缺口：非北京城市无逐班数据（官方不发布，已确认不编造）；站内换乘步行分钟只有北京有逐对数据，其他城市只能用固定 5 分钟兜底。

## 实现方案（草稿，未动代码）

1. TransferLabels.swift 新增 `routeSegmentChecks(r) -> [SegCheck]`：逐段返回 (可乘/赶不上/无数据， 该段上车站、线、末班时刻、预计到达时刻)。北京走 fullTimetable 真班次：前段到达 = 所乘班次在下车站的发车分钟（同班次偏移），+ 换乘步行（bjTransferTimes → walkMinutesAt → 5 分钟兜底），在下一段上车站找 ≥ 到达时刻且终点覆盖下车站的班次；找不到 = 赶不上。非北京走窗口检查（现有 segOperatingAt 逻辑）但到达估算保留 stops×2 并标记 estimated。
2. `routeOpWarning` 改为逐段版：任一段赶不上，返回点名该段的文案（如「⚠ 第2段赶不上末班车：郭公庄 9号线末班 22:39」），新字符串进 SettingsStrings.swift（tr.op.segOver 等，三语）。环线段在警告里改用 segOperatingStrict（顺带修环线首段永不警告的问题）；非 strict 的 segOperatingAt 环线放行只保留给无数据兜底。
3. TransferView.swift：卡片/详情 ⚠ 沿用现有三处调用点（函数签名不变即可）；结果排序把赶不上末班的路线降到最后并在卡片上标红该段（RouteChainView 对应段徽章加红），全赶不上时维持现有「线路不在运营时间，无法出行」门控不变。NotesView/MeetingPoint 复用同一函数。
4. web/template.html 同步镜像（routeOpWarning/routeOperable 两处）。
5. 与房-9跨线车的衔接：跨线直通段在规划里是一段（无换乘），末班检查按跨线车班次查（FS 往东管头南且在郭公庄不停靠换乘的班次集合，待跨线车子任务给出班次标记后接入 SegCheck 的北京真班次路径）；与「确定的班次」衔接：SegCheck 找到的班次就是详情页要锚定的确定班次（发车/到达/方向/本车终点），两项共用同一次逐段班次解析。

改动文件清单：app/TransferLabels.swift、app/TransferView.swift、app/SettingsStrings.swift、app/NotesView.swift（复用点）、web/template.html。数据文件不动（北京字段齐全；其他城市维持窗口检查）。

状态：仅调查+方案，未改代码、未构建、未真机验。等与房-9跨线车、确定的班次同批实施。
