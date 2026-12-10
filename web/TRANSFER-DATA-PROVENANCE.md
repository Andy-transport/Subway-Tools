# 北京换乘时间数据溯源与处置记录

记录日期：2026-12-10

## 来源追溯

- 原始研究：`~/workspace/metroman-research/`（README.md、
  beijing-transfer-times-method.md、beijing-transfer-times.json）。
- 数据来源为 metroman.cn（地铁通）北京线路规划器公开页面，
  2026-11-20 研究、2026-11-23 至 2026-11-28 多个出发时刻采样。
- metroman.cn 不发布换乘时间/距离表。原数据集的方法是：对北京
  104 个换乘站、252 个有向线路对设计 OD，约 800 次顺序查询
  （间隔 1.2–1.8 秒），取每对「到达换乘站 → 下一班出发」的
  最小间隔作为换乘时间估计 `min`；覆盖 99 站、242 对。
- `dist` 不是实测值，而是按用户指定口径
  `dist = round(min × 75 / 10) × 10`（75 米/分钟）由时间反推。
- App 内 `web/transfer-times-bj.json` 与研究数据集同源，仅把
  出站换乘标记字段 `out: 1` 改名为 `nc: 1`，数值未变。
- 未取得 MetroMan 对该衍生数据集的授权；删除注释不改变来源。

## 处置（2026-12-10 整改）

- 该数据集不再随包分发、不再被原生或网页代码加载使用：
  原生 `TransferData` 不再读取 `transfer/bj/transfer-times.json`，
  `build.sh` 不再拷贝且有缺席守卫，网页离线包内联为空对象。
- 换乘时间回退到通用估计（站内 5 分钟等既有 fallback）与
  实测 `transfer-dist-bj.json` 距离数据，不编造数值。
- 源文件 `web/transfer-times-bj.json` 暂保留在本地仓库仅作
  溯源证据，不进入安装包；如需彻底删除由维护者决定。
- 其他换乘数据（transfer-dist / carriage / doors）与本数据集
  来源不同，未在本记录范围内。
