# Full-day timetables — Guangzhou / Shenzhen: NOT AVAILABLE (checked 2026-12-06)

Task: harvest per-station full-day departure lists (bj-full.json
format) for gz/sz from the official metro websites.
**Result: neither operator publishes full-day departure lists in
any harvestable official form. No gz-full.json / sz-full.json
was created — per the standing rule (official source only, no
fabrication, no derivation presented as real), the gaps stay
empty. First/last data (gz.json / sz.json) already covers every
station and is untouched.**

## What each official source actually publishes

- **Guangzhou （广州地铁， gzmtr.com):** passenger-service content
  lives on cs.gzmtr.com （乘客服务： 服务时间/首末班车 per line,
  per station first/last). The 广州地铁乘车码 WeChat miniprogram
  pilots 列车到站查询 (since 2025-10-28, lines 14/18/21/22
  only): next **three** planned arrivals per direction — not a
  full-day list. No full static departure lists found on the
  site, in app feature descriptions, or in any public API.
  The app backend host apppax.gzmtr.cn is reachable (POST-only
  JSON API), but the only timetable-adjacent feature it backs
  is the next-3-trains query above; reconstructing a "full day"
  by repeated querying would be derivation, not official data.
- **Shenzhen （深圳地铁， szmc.net):** 站点查询 page
  (`/shentieyunying/yunyingfuwu/zhandianchaxun/`) — per-station
  首末班车时间 (first/last, split 工作日/休息日/节假日）. The
  深圳地铁 miniprogram offers 首末班车 query + real-time train
  positions. Line 4's operator MTR （港铁深圳） publishes no
  full-day PDF timetable either (only third-party Moovit lists,
  which are frequency-derived). No full static departure lists
  found.

Beijing remains the exception: bjsubway.com publishes
per-station timetable posters with every departure (harvested
2026-12-01 → bj-full.json). Shanghai publishes official headway
periods (→ sh-headway.json, estimates labelled as such).
Neither mechanism exists for gz/sz as far as could be verified.
This matches the 2026-11-30 survey in
`~/workspace/timetable-sources/SOURCES.md` (gz 未确认/历史 B,
sz B; only Beijing A-tier among 29 cities).

## Reachability (2026-12-06, from this VM)

- www.gzmtr.com: reachable via curl (HTTP 200, group/news site;
  timetable content is NOT hosted there — 乘客服务 links point
  to cs.gzmtr.com).
- cs.gzmtr.com: curl 000 (connection failure), browser fetch
  network error — same VM-IP blocking seen with bjsubway.com,
  shmetro.com, chengdurail.com, njmetro.com.cn, cqmetro.cn.
- www.szmc.net: curl 000, browser fetch network error.
- apppax.gzmtr.cn: reachable (405 on GET — POST-only API);
  wx.gzmtr.com: 000.
- Third-party full schedules exist (Moovit etc.) but are
  frequency-derived, i.e. 推算 — not usable under the
  official-source rule. bendibao per-line tables are
  first/last only (already the basis of gz.json / sz.json
  coverage).

## Code state (no change by this task)

The display path is already generic (done by the cd/cq/nj
task, 2026-12-06): `TransferData.loadCity` loads
`timetable/<city>-full.json` for any city (nil when absent),
and the station page keys its "real times" display off
`hasFullTimetable`. build.sh copies `web/timetable/*.json`
wholesale into the app and appex. So if a future harvest
produces gz-full.json / sz-full.json, dropping the files in
is enough — no code change needed. This task changed no
shared files.

## Coverage accounting (existing first/last, verified 2026-12-06)

- gz.json: 317/317 stations (== stations.json), 798 direction
  entries: 758 with both first+last, 40 both-null (outward
  direction at termini — correct), 0 first-only/last-only.
  Lines: 1,2,3,4,5,6,7,8,9,10,11,12,13,14,18,21,22,APM,GF.
- sz.json: 351/351 stations (== stations.json), 866 direction
  entries: 832 with both first+last, 34 both-null (termini),
  0 first-only/last-only. Lines: 1,2,3,4,5,6,6B,7,8,9,10,11,
  12,13,14,16,20.
- Full-day lists: 0 stations in both cities (no official
  source). Next-train display for gz/sz therefore stays on
  the labelled-estimate path, same as before this task.

## What would unlock full timetables later

1. Cloud-browser transcription of cs.gzmtr.com / szmc.net
   would only yield first/last (already have it) — not full
   lists.
2. Real full lists would require the operators' app/mini-
   program timetable APIs (GZ next-3-trains is insufficient;
   SZ miniprogram is first/last + real-time). Reverse-
   engineering those needs app traffic capture, out of scope
   here.
3. If either operator starts publishing timetable posters
   like bjsubway.com, harvest → convert to bj-full.json
   format (`{station:{line:{dir:{"w":[min…],"e":[min…]}}}}`,
   minutes since 00:00) → drop in as gz-full.json /
   sz-full.json.
