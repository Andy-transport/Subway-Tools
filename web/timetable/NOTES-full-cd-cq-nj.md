# Full-day timetables — Chengdu / Chongqing / Nanjing: NOT AVAILABLE (checked 2026-12-06)

Task: harvest per-station full-day departure lists (bj-full.json
format) for cd/cq/nj from the official metro websites.
**Result: none of the three operators publishes full-day
departure lists. No cd-full.json / cq-full.json / nj-full.json
was created — per the standing rule (official source only, no
fabrication, no derivation presented as real), the gaps stay
empty.**

## What each official source actually publishes

- **Chengdu （成都轨道集团， chengdurail.com):** 首末班车时刻表
  page (`/ckfw/smbcskb.htm`, cited by bendibao) — first/last
  per station per direction. The 成都地铁 App offers 首末班
  query + real-time train positions/next-train estimates. No
  full static departure lists found on the site or in app
  feature descriptions.
- **Chongqing （重庆轨道交通， cqmetro.cn):** 首末班时间 page
  (`/smbsj.html`) — per-station first/last split by
  工作日/双休日 (incl. 环线 全程/半程 lasts). First/last
  only. The 渝畅行 app is real-time based.
- **Nanjing （南京地铁， njmetro.com.cn):** first/last per
  station (bendibao's per-line tables transcribe the official
  首末班 data; 周日至周四 / 周五周六 variants). The 与宁同行
  app advertises 列车时刻 via station query (real-time).
  No full static departure lists found.

Beijing is the exception: bjsubway.com publishes per-station
timetable posters with every departure (harvested 2026-12-01
→ bj-full.json). Shanghai publishes official headway periods
(→ sh-headway.json, estimates labelled as such). Neither
mechanism exists for cd/cq/nj as far as could be verified.

## Reachability (2026-12-06, from this VM)

- curl to chengdurail.com / njmetro.com.cn / cqmetro.cn:
  all connection failures (000) — same VM-IP blocking seen
  with bjsubway.com and shmetro.com.
- browser fetch: chengdurail homepage served from a
  363-day-old cache, njmetro homepage from a 78-day-old
  cache (JS-heavy, near-empty text); live fetch of
  chengdurail's smbcskb.htm failed; cqmetro smbsj.html
  content known from the search index cache (353 days old)
  — structure is unambiguously first/last tables.
- Third-party full schedules exist (e.g. Moovit) but are
  frequency-derived, i.e. 推算 — not usable under the
  official-source rule.

## Code change made (display path ready)

`TransferData.loadCity` now loads `timetable/<city>-full.json`
for any city (nil when absent), and the station page's
"real times" note keys off `hasFullTimetable` instead of
`city == "bj"`. If a future harvest produces a full table
for any city, dropping the file in is enough. First/last
display (cd.json / cq.json / nj.json) is untouched.

## Coverage accounting (for the record)

- cd: 17 lines, 364 stations, 920 direction entries in
  cd.json — full-table coverage 0 (no official source).
- cq: 16 lines (incl. 环线 key "0", branches 3B/6B/6C,
  JT/BT), 282 stations, 690 direction entries — 0.
- nj: 15 lines, 263 stations, 606 direction entries — 0.
