# 步行距离取舍 + 车门提示 — 调查记录（2026-12-06）

需求来源：用户第五张图（京轨时刻海报「为了快 1 分钟，多走 150 米长通道？」）：路线结果显示总步行米数并做取舍对比（知春路 331 米 09:08 到 vs 西土城 184 米 09:09 到，「只晚 1 分钟，步行少走近一半」）；详情显示「步行 184 米」+ 车门提示（21 车门换乘最近 / 右侧开门）+「不准确？」反馈入口。与房-9跨线、末班逐段、确定的班次、到达倒推、灵活班次、自定义路线同批。

## 1. 现状

### 路线结果显示步行距离吗
- **路线卡（列表）不显示**：`RouteCardView`（app/TransferView.swift:2030）只显示 出发→到达、分钟、票价、换乘次数、里程（metaText 2086），无步行米数。
- **详情页头部显示但只算虚拟换乘**：`sumText`（TransferView.swift:2649）拼 `walkDistTotal(r)`（TransferLabels.swift:147），该函数**只累加虚拟/出站换乘距离**（transfers.json，仅 4 条：木樨地 约590米、大钟寺 约620米、复兴门-太平桥 约700米、广安门内-牛街），**站内换乘步行距离完全没进总数**。草房→西二旗这类纯站内换乘路线，详情头部步行显示为空。
- **每个换乘节点单独显示**：`transferNodeText`（TransferLabels.swift:109）显示「站内换乘 · 约{dist}米」（tr.transferDist），数据来自 `transferDistFor`（L71，transfer-dist-bj.json）；无实测值时用 transfer-times-bj.json 的估计（tr.transferEst，标预估）或 nc/out 标注。详情展开区还有 tdWalkDist / transferNcDist 等分支（web/template.html:3029 镜像）。

### 四个数据文件是什么、覆盖多少（本地逐站算过，2026-12-06）
北京换乘站共 111 座、有向换乘对 266 个（routes.json 推导）。

| 文件 | 内容 | 站数 | 有向对覆盖 |
|---|---|---|---|
| transfer-dist-bj.json | 有向对 → 米数（实测图值，template.html:12358 注释） | 84 | 194/266 |
| transfer-times-bj.json | 有向对 → {min, dist, nc?, out?}（估计，dist 为分档值 150/230/300/380…） | 100 | 244/266 |
| transfer-carriage-bj.json | 站 → 线 → 方向 → {car, note}（建议车厢） | **仅 12**（东单/公主坟/军事博物馆/国贸/复兴门/大望路/建国门/木樨地/永安里/王府井/西单/马连洼，1 号线为主） | — |
| transfer-doors-bj.json | 站 → 线 → [{to, lines, doors/tip, dir?}]（车门号文本） | 69 | — |

- 两表并集覆盖 256/266 有向对；**缺 10 对 / 5 站**：同济南路 T1↔YZ、经海路 T1↔YZ、荣京东街 T1↔YZ（亦庄 T1 三站）、安贞门 10↔8、龙泽西 13↔18。
- **两表 dist 互相矛盾**：共同覆盖的对里 177 对数值不一致（如呼家楼 6>10：dist 表 80 米、times 表 230 米；西土城 10>CP：270 vs 230）。现行显示优先 dist 表（实测），times 表只作估计兜底 + nc/out 标记——这个优先级要保留，取舍对比也必须用同一口径，否则同一路线在卡片和详情会对不上。
- 海报数字（知春路 331 / 西土城 184）与我们数据不同：知春路不在 dist 表（times 估 300）、西土城 dist 表 270。**不得照抄海报数字**，以我们数据为准。
- 全部四个文件都是北京专用；其他城市无任何换乘步行数据。

### 排序里步行距离权重
- **零权重**。`sortedRoutes`（TransferLabels.swift:1077）：耗时最短=minutes→transfers；路径最短=stops→transfers；节省票价=fare→minutes；推荐=（耗时≤2×最快分组）→transfers→minutes→stops + `dominanceCorrected`（TransferEngine.swift:551，支配键也只有 minutes/transfers/km）。寻路成本（TransferEngine.swift:453）= 站数×2 + 换乘×5（站内换乘一律 5 分钟，与实际步行米数无关），虚拟换乘才用 walkMinutesFor 的实测分钟。步行米数不进寻路、不进排序、不进支配判定。

### 车门提示现状
- **有，但覆盖有限**：详情换乘节点下显示 `carriageLines`（建议车厢，TransferLabels.swift:351，仅 12 站命中才有）、`doorLines`/`tipLines`（车门号文本，L405/L409，69 站）。TransferView.swift:2781-2783、2831-2833 已渲染。web/template.html 同步镜像（trd-carriage/trd-doors）。
- **开门侧（左/右侧开门）数据不存在**：transfer-doors/carriage 两个 JSON 和 Swift 代码里 grep「开门/左侧/右侧」均为空。海报的「右侧开门」我们没有数据源，不能编。
- **「不准确？」反馈入口不存在**。App 无自有服务器、登录已去掉，反馈只能走本地（如复制文本/系统分享）或跳外部渠道，需用户定。

## 2. 数据够不够算总步行米数
- 公式：每条路线总步行 = Σ各换乘节点（transferDistFor 实测值 ?? times.dist 估计值）+ Σ虚拟换乘 dist。字段都现成，北京 256/266 对有值，绝大多数北京路线可全覆盖算出。
- 缺失处理（按既定规则：不编造、估计标预计、留空留空）：
  - 节点只有 times.dist → 计入但整条路线标「含预估」；
  - 节点两表都缺（10 对）→ 该节点不计、总数标「部分」或整条不显示总数（二选一，倾向标「约X米（部分）」并在详情节点留空）；
  - **不能用 min 反推米数**：times.min 是 2/3/4 分钟分档、dist 也是分档，两者非线性对应，反推等于编造；缺 dist 时只能留空。
  - 非北京城市：整项留空，不显示步行米数。
- 车门提示扩展缺口：carriage 只有 12 站、doors 69 站，其余站留空（现状即如此）；开门侧需新采数据（站台开门方向可按线路/站台类型推导，但属新数据工作，本批不做、留空）。

## 3. 实现方案（草稿，未推送未构建）
1. **总数函数**：TransferLabels.swift 新增 `walkTotalMeters(r) -> (meters: Int, complete: Bool, hasEstimate: Bool)`：逐换乘节点取 transferDistFor ?? transferEstFor.dist，虚拟段取 transfers.json 的 dist 数字；任一节点无值 → complete=false。`walkDistTotal`（详情头部）改为基于它输出「步行约X米」/「步行约X米（部分）」；路线卡 metaText 追加同字段（complete 才显示，避免卡片出现误导总数——或显示带「部分」后缀，待定）。
2. **取舍对比文案**：在 sortedRoutes 推荐序结果上做相邻对比（TransferView 列表层计算）：若路线 B 比最快路线 A 晚 ≤2 分钟且步行少 ≥100 米（两条都 complete），在 B 卡片加一行「只晚 X 分钟，步行少走 Y 米」；A 卡片可加「步行 X 米」常驻显示。阈值（2 分钟/100 米）写成常量便于调。排序键本身不动（避免动推荐序既有行为），只加文案；如需「步行最少」排序 tab 另议。
3. **车门提示**：详情节点已渲染 carriage/doors/tip 三行，保持；新增开门侧需数据先行，本批只预留字段位（doors 条目加可选 `side`，有数据才显示）。「不准确？」入口：节点 guide 行尾加小字按钮，点击走系统分享/复制「站名+线路+提示内容」文本（无服务器上报），文案待用户确认渠道。
4. **改动文件**：app/TransferLabels.swift（总数函数+取舍判定）、app/TransferView.swift（卡片 meta、详情 sumText、反馈入口）、app/SettingsStrings.swift（新文案 key：tr.walkTotal/tr.walkPartial/tr.tradeoff/tr.feedback 等）、web/template.html（镜像同步：walkDistTotal/卡片/文案）。数据文件不动；缺的 10 对和开门侧列入后续采数清单。
5. **同批衔接**：确定的班次/到达倒推/灵活班次共用逐班解析后，耗时从估算变真班次差，取舍对比的「晚 X 分钟」应改用真班次到达差（本方案先按现 minutes 字段，接口留 RouteOption.minutes，锚定后自动受益）；末班逐段的赶不上路线已降最后，取舍文案不给赶不上路线加；房-9跨线直通段无换乘节点，步行自然为 0 不计；自定义路线指定换乘站后，取舍对比只在同 OD 候选间比，指定路线不参与自动对比文案。

## 缺口清单
- 10 个有向对无步行数据（同济南路/经海路/荣京东街 T1↔YZ、安贞门、龙泽西）——留空/标部分，不反推。
- carriage 覆盖仅 12 站、doors 69/111 站——其余留空。
- 开门侧数据完全没有——需新采，本批留空。
- 非北京城市无步行数据——整项留空。
- 「不准确？」反馈渠道（分享/复制/外部链接）待用户定。
- 未改代码、未推送、未构建、未真机验，不得称已实现。
