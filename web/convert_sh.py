#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Shanghai official timetable integration (2026-12-01 harvest).

Reads the browser-transcribed official tables in
~/workspace/sh-timetable-harvest/ (service.shmetro.com/hcskb,
transcribed 2026-12-01), then:
  1. calibrates web/timetable/sh.json first/last values
     (standard group: ungrouped, or Sun-Thu where the page
     splits Sun-Thu / Fri-Sat; full-length trains only --
     short-turn columns are NOT folded into sh.json),
  2. writes web/timetable/sh-headway.json with the official
     period headways (for next-train estimates, still labelled
     as estimates), the Fri/Sat extended lasts (lastExt) and
     the short-turn direction columns (shortDirs),
  3. writes a diff report to
     ~/workspace/sh-timetable-harvest/sh-calibration-diff.md.

Conventions (matching the existing sh.json):
  - terminus station's own-direction entry stays null/null
    (the harvest's arrival-marked times are arrivals);
  - cross-midnight lasts keep clock format ("00:12");
  - ring line 4: last = max(full-loop, terminus-Yishanlu)
    per direction (verified against pre-existing sh.json).
"""
import json
import re
from pathlib import Path

HARVEST = Path.home() / "workspace/sh-timetable-harvest"
BASE = Path(__file__).resolve().parent  # web/
TT = BASE / "timetable"

# ---------------------------------------------------------------- parse

TOKEN = re.compile(
    r"(?P<st>[^\s；;：:，,、]+?)\s+(?:(?P<next>次)?(?P<t>\d{1,2}:\d{2})(?P<arr>（到达）)?|(?P<miss>缺)(?:（页面为--）)?)"
)

def parse_tokens(body):
    out = []
    for m in TOKEN.finditer(body):
        st = m.group("st")
        if m.group("miss"):
            out.append((st, None, False, False))
        else:
            hh, mm = m.group("t").split(":")
            out.append((st, f"{int(hh):02d}:{int(mm):02d}",
                        bool(m.group("arr")), bool(m.group("next"))))
    return out

# data[line][harvestDir][kind][group] = {station: (time|None, arrival, nextDay)}
# kind: first/last ; group: normal/friSat
DATA = {}

def put(line, hdir, kind, group, tokens):
    slot = DATA.setdefault(line, {}).setdefault(hdir, {}) \
               .setdefault(kind, {}).setdefault(group, {})
    for st, t, arr, nxt in tokens:
        # ring line lists the terminus twice (departure + arrival);
        # keep the departure entry
        if st in slot and slot[st][1] and not arr:
            slot[st] = (t, arr, nxt)
        elif st not in slot:
            slot[st] = (t, arr, nxt)

def group_of(s):
    if s is None:
        return "normal"
    if "周五-周六" in s:
        return "friSat"
    return "normal"  # Sun-Thu / both-same / ungrouped

def parse_format_a(path, line):
    """line-1.md / line-2.md: '## ...' sections."""
    text = path.read_text(encoding="utf-8")
    parts = re.split(r"^## ", text, flags=re.M)
    for part in parts:
        m = re.match(r"往(.+?) (首班|末班)(?: (周日-周四|周五-周六))?", part)
        if not m:
            continue
        hdir, kind, grp = m.group(1), m.group(2), m.group(3)
        body = part.split("\n", 1)[1] if "\n" in part else ""
        toks = parse_tokens(body)
        if toks:
            put(line, hdir, "first" if kind == "首班" else "last",
                group_of(grp), toks)

LINE_HDR = re.compile(r"^## (?:(\d+)号线|浦江线|市域机场线|磁浮线)")
DATA_LINE = re.compile(
    r"^往(?P<dir>.+?) (?P<kind>首班|末班)(?P<grp>周日-周四|周五-周六|（两组相同）|周五-周六（仅此组有列）|周五-周六（仅此组）)?[：:](?P<body>.*)$")
RING_LINE = re.compile(r"^(内圈|外圈) (首班|末班全程|末班终点宜山路)[：:](.*)$")

def parse_format_b(path):
    """Inline data-line files."""
    line = None
    for raw in path.read_text(encoding="utf-8").splitlines():
        s = raw.strip()
        m = LINE_HDR.match(s)
        if m:
            line = m.group(1) or ("PJ" if "浦江" in s else "AIR" if "市域" in s else "MAG")
            continue
        if line is None:
            continue
        m = RING_LINE.match(s)
        if m:
            ring, what, body = m.groups()
            toks = parse_tokens(body)
            if what == "首班":
                put(line, ring, "first", "normal", toks)
            elif what == "末班全程":
                put(line, ring, "lastFull", "normal", toks)
            else:
                put(line, ring, "lastTerm", "normal", toks)
            continue
        m = DATA_LINE.match(s)
        if m:
            toks = parse_tokens(m.group("body"))
            if toks:
                put(line, m.group("dir"),
                    "first" if m.group("kind") == "首班" else "last",
                    group_of(m.group("grp")), toks)

def parse_format_c(path):
    """line-9-10-11-raw.txt browser report format."""
    text = path.read_text(encoding="utf-8")
    line = None
    hdir = None
    for raw in text.splitlines():
        s = raw.strip()
        m = re.match(r"(\d+)号线 → 开往(.+)$", s)
        if m:
            line, hdir = m.group(1), m.group(2)
            hdir = re.sub(r"（.*$", "", hdir).strip()
            continue
        if line is None or hdir is None:
            continue
        m = re.match(r"【(首班|末班)(?:·(周日-周四|周五-周六))?(?:（[^）]*）)?】(.*)$", s)
        if m:
            body = m.group(3)
            if "页面未设此列" in body:
                continue
            toks = parse_tokens(body)
            if toks:
                put(line, hdir, "first" if m.group(1) == "首班" else "last",
                    group_of(m.group(2)), toks)

def parse_maglev(path):
    text = path.read_text(encoding="utf-8")
    m = re.search(r"龙阳路站：首班 (\d{2}:\d{2})；末班 (\d{2}:\d{2})", text)
    if m:
        put("MAG", "浦东1号2号航站楼", "first", "normal",
            [("龙阳路", m.group(1), False, False)])
        put("MAG", "浦东1号2号航站楼", "last", "normal",
            [("龙阳路", m.group(2), False, False)])
    m = re.search(r"浦东1号2号航站楼站：首班 (\d{2}:\d{2})；末班 (\d{2}:\d{2})", text)
    if m:
        put("MAG", "龙阳路", "first", "normal",
            [("浦东1号2号航站楼", m.group(1), False, False)])
        put("MAG", "龙阳路", "last", "normal",
            [("浦东1号2号航站楼", m.group(2), False, False)])

parse_format_a(HARVEST / "line-1.md", "1")
parse_format_a(HARVEST / "line-2.md", "2")
for f in ["line-3-4-5.md", "line-6-7-8.md", "line-12-13-14.md",
          "line-15-16-17-18.md", "line-pj-airport-maglev.md"]:
    parse_format_b(HARVEST / f)
parse_format_c(HARVEST / "line-9-10-11-raw.txt")
parse_maglev(HARVEST / "line-pj-airport-maglev.md")

# fix known mojibake from transcription
for line in DATA.values():
    for hdir in line.values():
        for kind in hdir.values():
            for grp in kind.values():
                for st in list(grp.keys()):
                    if "�" in st:
                        grp[st.replace("�", "方")] = grp.pop(st)

# ---------------------------------------------------------------- mapping

routes = json.loads((BASE / "shanghai" / "routes.json").read_text(encoding="utf-8"))
ROUTE_STATIONS = {}
for k, v in routes["lines"].items():
    ROUTE_STATIONS[k] = v["stations"]
ALL_ROUTE_NAMES = set()
for v in ROUTE_STATIONS.values():
    ALL_ROUTE_NAMES.update(v)
ALL_ROUTE_NAMES.update(["三林南", "康桥东", "上海国际旅游度假区"])  # AIR-only

SHORT_DIRS = {  # harvest short-turn columns -> stored, not in sh.json
    ("1", "上海火车站"), ("2", "广兰路"), ("7", "祁华路"),
    ("9", "杨高中路"), ("9", "佘山"), ("10", "新江湾城"),
    ("11", "安亭"), ("13", "华鹏路"),
}

def svc_min(t, nxt):
    hh, mm = int(t[:2]), int(t[3:])
    v = hh * 60 + mm
    if nxt or v < 240:
        v += 1440
    return v

def clock(svc):
    v = svc % 1440
    return f"{v // 60:02d}:{v % 60:02d}"

# candidate[(station, line, appDir)] = {"first": t|None, "last": t|None,
#                                      "lastExt": t|None}
CAND = {}
SHORT = {}   # (line, hdir) -> {station: {"first":..,"last":..,"lastExt":..}}

def set_cand(st, line, appdir, kind, val):
    CAND.setdefault((st, line, appdir), {})[kind] = val

def feed(line, hdir, appdir, station_filter=None):
    """Copy harvest (line,hdir) into candidate app dir."""
    d = DATA.get(line, {}).get(hdir, {})
    for kind in ("first", "last"):
        for grp in ("normal", "friSat"):
            for st, (t, arr, nxt) in d.get(kind, {}).get(grp, {}).items():
                if station_filter and st not in station_filter:
                    continue
                if arr:
                    continue  # arrival at terminus -> App null
                if st == appdir:
                    continue  # own-direction terminus -> App null
                key = kind if grp == "normal" else "lastExt"
                if grp == "friSat" and kind == "first":
                    continue
                set_cand(st, line, appdir, key, t)  # t may be None (missing)

def feed_short(line, hdir):
    d = DATA.get(line, {}).get(hdir, {})
    out = SHORT.setdefault((line, hdir), {})
    for kind in ("first", "last"):
        for grp in ("normal", "friSat"):
            for st, (t, arr, nxt) in d.get(kind, {}).get(grp, {}).items():
                if t is None:
                    continue
                key = kind if grp == "normal" else "lastExt"
                out.setdefault(st, {})[key] = t

SIMPLE = ["1", "2", "3", "6", "7", "8", "9", "12", "13", "14",
          "15", "16", "17", "18", "PJ", "AIR", "MAG"]
for line in SIMPLE:
    for hdir in DATA.get(line, {}):
        if (line, hdir) in SHORT_DIRS:
            feed_short(line, hdir)
        else:
            feed(line, hdir, hdir)

# L5: three dirs direct
for hdir in DATA.get("5", {}):
    feed("5", hdir, hdir)

# L4 ring: inner->内环 outer->外环; last = max(full, terminus-Yishanlu)
for ring, appdir in [("内圈", "内环"), ("外圈", "外环")]:
    d = DATA.get("4", {}).get(ring, {})
    for st, (t, arr, nxt) in d.get("first", {}).get("normal", {}).items():
        if not arr:
            set_cand(st, "4", appdir, "first", t)
    lasts = {}
    for src in ("lastFull", "lastTerm"):
        for st, (t, arr, nxt) in d.get(src, {}).get("normal", {}).items():
            if arr or t is None:
                continue
            v = svc_min(t, nxt)
            if st not in lasts or v > lasts[st]:
                lasts[st] = v
    for st, v in lasts.items():
        set_cand(st, "4", appdir, "last", clock(v))

# L10 special mapping (see report)
L10_BRANCH = {"航中路", "紫藤路", "龙柏新村"}
L10_HQ = {"虹桥火车站", "虹桥2号航站楼", "虹桥1号航站楼", "上海动物园"}
L10_MAIN = set(ROUTE_STATIONS["10"]) - L10_HQ  # Longxi..Jilong
feed("10", "基隆路", "基隆路")
feed("10", "航中路", "航中路", station_filter=L10_MAIN)
feed("10", "航中路", "基隆路", station_filter=L10_HQ)
feed("10", "虹桥火车站", "虹桥火车站", station_filter=L10_MAIN)
feed("10", "虹桥火车站", "航中路", station_filter=L10_BRANCH)
feed_short("10", "新江湾城")

# L11: three dirs direct; Antin short
for hdir in DATA.get("11", {}):
    if ("11", hdir) in SHORT_DIRS:
        feed_short("11", hdir)
    else:
        feed("11", hdir, hdir)

# ---------------------------------------------------------------- calibrate

sh_path = TT / "sh.json"
sh = json.loads(sh_path.read_text(encoding="utf-8"))
changes, fills, flags, harvest_only = [], [], [], []

for (st, line, appdir), vals in sorted(CAND.items()):
    dirs = sh.get(st, {}).get(line)
    if dirs is None:
        harvest_only.append(f"{st} L{line} dir={appdir} (no such line entry in sh.json)")
        continue
    entry = next((x for x in dirs if x["dir"] == appdir), None)
    if entry is None:
        harvest_only.append(f"{st} L{line} dir={appdir} (no such dir in sh.json)")
        continue
    for kind in ("first", "last"):
        if kind not in vals:
            continue
        new, old = vals[kind], entry.get(kind)
        if new is None:
            if old is not None:
                flags.append(f"{st} L{line} 往{appdir} {kind}: harvest=missing app={old} (kept)")
            continue
        if old != new:
            (changes if old is not None else fills).append(
                f"{st} L{line} 往{appdir} {kind}: {old} -> {new}")
            entry[kind] = new

# station-name alignment check
harvest_names = set()
for line in DATA.values():
    for hdir in line.values():
        for kind in hdir.values():
            for grp in kind.values():
                harvest_names.update(grp.keys())
unmatched = sorted(harvest_names - ALL_ROUTE_NAMES - set(sh.keys()))

# monotonicity soft check along route order (normal group, main dirs)
mono_warn = []
for line in SIMPLE + ["5", "10", "11"]:
    sts = ROUTE_STATIONS.get(line, [])
    for hdir, kinds in DATA.get(line, {}).items():
        if (line, hdir) in SHORT_DIRS:
            continue
        for kind in ("first", "last"):
            seq = kinds.get(kind, {}).get("normal", {})
            vals = [(st, svc_min(t, nxt)) for st in sts
                    if st in seq and seq[st][0] is not None
                    for t, arr, nxt in [seq[st]]]
            if len(vals) < 3:
                continue
            diffs = [vals[i + 1][1] - vals[i][1] for i in range(len(vals) - 1)]
            pos = sum(1 for x in diffs if x > 0)
            neg = sum(1 for x in diffs if x < 0)
            bad = [f"{vals[i][0]}->{vals[i+1][0]} {diffs[i]:+d}"
                   for i in range(len(diffs))
                   if (pos >= neg and diffs[i] < -30) or (neg > pos and diffs[i] > 30)]
            if bad:
                mono_warn.append(f"L{line} 往{hdir} {kind}: " + ", ".join(bad[:4]))

# station counts per line
counts = {}
for line, dirs in DATA.items():
    sts = set()
    for kinds in dirs.values():
        for grp in kinds.values():
            for g in grp.values():
                sts.update(g.keys())
    counts[line] = len(sts)

sh_path.write_text(json.dumps(sh, ensure_ascii=False, indent=2) + "\n",
                   encoding="utf-8")

# ---------------------------------------------------------------- report
rep = []
rep.append("# 上海 sh.json 校准报告（2026-12-01 官网抄录）\n")
rep.append(f"- 改动（旧值→新值）: {len(changes)} 条")
rep.append(f"- 填补（null→值）: {len(fills)} 条")
rep.append(f"- 标记未改（harvest=缺但 App 有值）: {len(flags)} 条")
rep.append(f"- harvest 有但 sh.json 无对应条目: {len(harvest_only)} 条")
rep.append(f"- 未对齐站名: {unmatched}")
rep.append(f"- 每线抄录站数: {counts}")
rep.append("\n## 改动\n" + "\n".join(f"- {c}" for c in changes))
rep.append("\n## 填补\n" + "\n".join(f"- {c}" for c in fills))
rep.append("\n## 标记未改\n" + "\n".join(f"- {c}" for c in flags))
rep.append("\n## harvest-only\n" + "\n".join(f"- {c}" for c in harvest_only))
rep.append("\n## 单调性警告（>30min 反向跳变，多为区间车始发/支线汇入，需人工看）\n"
           + "\n".join(f"- {c}" for c in mono_warn))
(HARVEST / "sh-calibration-diff.md").write_text("\n".join(rep) + "\n",
                                                encoding="utf-8")
print(f"changes={len(changes)} fills={len(fills)} flags={len(flags)} "
      f"harvest_only={len(harvest_only)} unmatched={unmatched}")
print("counts:", counts)
print("mono warnings:", len(mono_warn))
for w in mono_warn:
    print(" ", w)

# ---------------------------------------------------------------- headway
# Official period headways transcribed from the harvest files'
# interval tables. Values: "average X" -> X; range "X~Y" -> midpoint;
# "X分Y秒" -> X + Y/60. Periods are service-day minutes
# (04:00 = 240 ... 28:00 = 1680). Day sets: wd = Mon-Fri
# (Mon-Thu when a line has its own fri table), fri, we = Sat/Sun,
# ext = Fri/Sat extended-operation window.
# A period is [from, to, hw] or [from, to, hw, {appDir: hw}].

def _m(s):
    hh, mm = int(s[:2]), int(s[3:])
    v = hh * 60 + mm
    return v + 1440 if v < 240 else v

def P(explicit, rest):
    """Build full 240..1680 coverage from explicit periods + rest value."""
    out = []
    cur = 240
    for item in explicit:
        f, t = _m(item[0]), _m(item[1])
        if f > cur:
            out.append([cur, f, rest])
        out.append([f, t] + list(item[2:]))
        cur = t
    if cur < 1680:
        out.append([cur, 1680, rest])
    return out

def S(frm, to, periods):
    return {"from": frm, "to": to, "periods": periods}

HEADWAY = {
    "1": [S("莘庄", "富锦路", {
        "wd": P([("07:00", "09:00", 2.5), ("09:00", "17:00", 5),
                 ("17:00", "19:00", 3)], 6.5),
        "fri": P([("07:00", "09:00", 2.5), ("09:00", "15:00", 5),
                  ("15:00", "19:00", 3)], 6.5),
        "we": P([("09:00", "20:00", 4)], 9),
        "ext": [[1350, 1680, 12.5]],
    })],
    "2": [
        S("蟠祥路·国家会计学院", "淞虹路", {
            "wd": P([("07:30", "10:00", 3.75), ("10:00", "17:00", 5),
                     ("17:00", "20:30", 4.5)], 7.5),
            "we": P([("08:30", "20:30", 4)], 7.5)}),
        S("淞虹路", "广兰路", {
            "wd": P([("07:30", "10:00", 2.5), ("10:00", "17:00", 5),
                     ("17:00", "20:30", 3)], 7.5),
            "we": P([("08:30", "20:30", 4)], 7.5)}),
        S("广兰路", "浦东1号2号航站楼", {
            "wd": P([("07:30", "10:00", 3.75), ("10:00", "17:00", 5),
                     ("17:00", "20:30", 4.5)], 7.5),
            "we": P([("08:30", "20:30", 4)], 7.5)}),
    ],
    "3": [
        S("上海南站", "长江南路", {
            "wd": P([("07:30", "09:30", 5.33, {"江杨北路": 6.67, "上海南站": 4}),
                     ("09:30", "17:00", 8), ("17:00", "19:30", 5)], 9),
            "we": P([("08:00", "20:00", 6.5)], 8.5)}),
        S("长江南路", "江杨北路", {
            "wd": P([("07:30", "09:30", 5.33, {"江杨北路": 6.67, "上海南站": 4}),
                     ("09:30", "17:00", 8), ("17:00", "19:30", 5)], 9),
            "we": P([("08:00", "20:00", 13)], 10.5)}),
    ],
    "4": [S("宜山路", "上海体育馆", {
        "wd": P([("07:30", "09:00", 5.33, {"内环": 4, "外环": 6.67}),
                 ("09:00", "17:00", 8), ("17:00", "19:30", 5)], 11),
        "we": P([("08:00", "20:00", 6.5)], 11),
    })],
    "5": [
        S("莘庄", "东川路", {
            "wd": P([("07:00", "09:30", 2.5), ("09:30", "17:00", 6),
                     ("17:00", "20:00", 3)], 9.75),
            "we": P([("07:00", "20:00", 4.5)], 9.75)}),
        S("东川路", "奉贤新城", {
            "wd": P([("07:00", "09:30", 3.75), ("09:30", "17:00", 12),
                     ("17:00", "20:00", 4.5)], 9.75),
            "we": P([("07:00", "20:00", 9)], 9.75)}),
        S("东川路", "闵行开发区", {
            "wd": P([("07:00", "09:30", 7.5), ("09:30", "17:00", 12),
                     ("17:00", "20:00", 9)], 9.75),
            "we": P([("07:00", "20:00", 9)], 9.75)}),
    ],
    "6": [
        S("港城路", "巨峰路", {
            "wd": P([("07:20", "09:00", 2), ("09:00", "16:30", 6.5),
                     ("16:30", "19:00", 3.75)], 11),
            "we": P([("08:00", "20:00", 5)], 11)}),
        S("巨峰路", "高青路", {
            "wd": P([("07:20", "09:00", 2), ("09:00", "16:30", 6.5),
                     ("16:30", "19:00", 2.5)], 5.5),
            "we": P([("08:00", "20:00", 6.5)], 5.5)}),
        S("高青路", "东方体育中心", {
            "wd": P([("07:20", "09:00", 4), ("09:00", "16:30", 6.5),
                     ("16:30", "19:00", 3.75)], 11),
            "we": P([("08:00", "20:00", 6.5)], 5.5)}),
    ],
    "7": [
        S("美兰湖", "祁华路", {
            "wd": P([("07:30", "09:00", 3.5), ("09:00", "17:30", 7),
                     ("17:30", "19:00", 6.75, {"花木路": 10, "美兰湖": 3.5})], 10.5),
            "we": P([("08:00", "20:00", 9)], 10.5)}),
        S("祁华路", "杨高南路", {
            "wd": P([("07:30", "09:00", 2.25, {"花木路": 2, "美兰湖": 2.5}),
                     ("09:00", "17:30", 7),
                     ("17:30", "19:00", 3.75, {"花木路": 5, "美兰湖": 2.5})], 6.5),
            "we": P([("08:00", "20:00", 6)], 6.5),
            "ext": [[1350, 1680, 18]]}),
        S("杨高南路", "花木路", {
            "wd": P([("07:30", "09:00", 4.5, {"花木路": 4, "美兰湖": 5}),
                     ("09:00", "17:30", 7), ("17:30", "19:00", 5.5)], 6.5),
            "we": P([("08:00", "20:00", 6)], 6.5),
            "ext": [[1350, 1680, 18]]}),
    ],
    "8": [
        S("市光路", "延吉中路", {
            "wd": P([("07:15", "09:20", 3.5), ("09:20", "17:00", 8.67),
                     ("17:00", "19:20", 5.5)], 11),
            "we": P([("08:00", "19:00", 5.5)], 11),
            "ext": [[1350, 1680, 12.5]]}),
        S("延吉中路", "东方体育中心", {
            "wd": P([("07:15", "09:20", 2.13, {"沈杜公路": 2.25, "市光路": 2}),
                     ("09:20", "17:00", 4.33), ("17:00", "19:20", 2.75)], 5.5),
            "we": P([("08:00", "19:00", 3.67)], 5.5),
            "ext": [[1350, 1680, 12.5]]}),
        S("东方体育中心", "沈杜公路", {
            "wd": P([("07:15", "09:20", 2.38, {"沈杜公路": 2.5, "市光路": 2.25}),
                     ("09:20", "17:00", 8.67), ("17:00", "19:20", 5.5)], 11),
            "we": P([("08:00", "19:00", 5.5)], 11),
            "ext": [[1350, 1680, 12.5]]}),
    ],
    "9": [
        S("上海松江站", "佘山", {
            "wd": P([("07:30", "09:00", 3.88, {"曹路": 2.75, "上海松江站": 5}),
                     ("09:00", "17:00", 6),
                     ("17:00", "19:30", 5.04, {"曹路": 6, "上海松江站": 4.08})], 9),
            "we": P([("08:00", "20:00", 5)], 8)}),
        S("佘山", "杨高中路", {
            "wd": P([("07:30", "09:00", 2.17, {"曹路": 1.83, "上海松江站": 2.5}),
                     ("09:00", "17:00", 6),
                     ("17:00", "19:30", 2.63, {"曹路": 3, "上海松江站": 2.25})], 9),
            "we": P([("08:00", "20:00", 5)], 8),
            "ext": [[1375, 1680, 17]]}),
        S("杨高中路", "金吉路", {
            "wd": P([("07:30", "09:00", 2.17, {"曹路": 1.83, "上海松江站": 2.5}),
                     ("09:00", "17:00", 6),
                     ("17:00", "19:30", 5.5, {"曹路": 6, "上海松江站": 5})], 9),
            "we": P([("08:00", "20:00", 5)], 8)}),
        S("金吉路", "曹路", {
            "wd": P([("07:30", "09:00", 5.25, {"曹路": 5.5, "上海松江站": 5}),
                     ("09:00", "17:00", 6),
                     ("17:00", "19:30", 5.5, {"曹路": 6, "上海松江站": 5})], 9),
            "we": P([("08:00", "20:00", 5)], 8)}),
    ],
    "10": [
        S("虹桥火车站", "龙溪路", {
            "wd": P([("07:30", "09:00", 4), ("09:00", "17:30", 6),
                     ("17:30", "20:00", 4.5)], 6.5),
            "we": P([("07:00", "22:30", 6)], 6.5),
            "ext": [[1350, 1680, 14.5]]}),
        S("航中路", "龙溪路", {
            "wd": P([("07:30", "09:00", 7.88), ("09:00", "17:30", 12),
                     ("17:30", "20:00", 9)], 10),
            "we": P([("07:00", "22:30", 10)], 10)}),
        S("龙溪路", "江湾体育场", {
            "wd": P([("07:30", "09:00", 2.5), ("09:00", "17:30", 4),
                     ("17:30", "20:00", 3)], 9),
            "we": P([("07:00", "22:30", 3.75)], 9),
            "ext": [[1350, 1680, 14.5]]}),
        S("江湾体育场", "新江湾城", {
            "wd": P([("07:30", "09:00", 4.88), ("09:00", "17:30", 6),
                     ("17:30", "20:00", 4.5)], 9),
            "we": P([("07:00", "22:30", 5)], 9),
            "ext": [[1350, 1680, 14.5]]}),
        S("新江湾城", "基隆路", {
            "wd": P([("07:30", "09:00", 4.88), ("09:00", "17:30", 6),
                     ("17:30", "20:00", 4.5)], 9),
            "we": P([("07:00", "22:30", 10)], 9)}),
    ],
    "11": [
        S("嘉定北", "嘉定新城", {
            "wd": P([("07:30", "09:00", 8.13, {"迪士尼": 7.5, "嘉定北": 8.75}),
                     ("09:00", "18:00", 12),
                     ("18:00", "19:00", 6.5, {"迪士尼": 7, "嘉定北": 6})], 11),
            "we": P([("08:00", "20:00", 10)], 11)}),
        S("花桥", "嘉定新城", {
            "wd": P([("07:30", "09:00", 8.13, {"迪士尼": 7.5, "花桥": 8.75}),
                     ("09:00", "18:00", 12),
                     ("18:00", "19:00", 6.5, {"迪士尼": 7, "花桥": 6})], 11),
            "we": P([("08:00", "20:00", 10)], 11)}),
        S("嘉定新城", "南翔", {
            "wd": P([("07:30", "09:00", 3.1, {"迪士尼": 2.75, "嘉定北": 3.75, "花桥": 3.75}),
                     ("09:00", "18:00", 6),
                     ("18:00", "19:00", 3, {"迪士尼": 3.5, "嘉定北": 2.5, "花桥": 2.5})], 6),
            "we": P([("08:00", "20:00", 5)], 7)}),
        S("南翔", "三林", {
            "wd": P([("07:30", "09:00", 2.25, {"迪士尼": 2, "嘉定北": 2.5, "花桥": 2.5}),
                     ("09:00", "18:00", 6),
                     ("18:00", "19:00", 3, {"迪士尼": 3.5, "嘉定北": 2.5, "花桥": 2.5})], 6),
            "we": P([("08:00", "20:00", 5)], 7)}),
        S("三林", "罗山路", {
            "wd": P([("07:30", "09:00", 3.38, {"迪士尼": 3, "嘉定北": 3.75, "花桥": 3.75}),
                     ("09:00", "18:00", 6),
                     ("18:00", "19:00", 3, {"迪士尼": 3.5, "嘉定北": 2.5, "花桥": 2.5})], 6),
            "we": P([("08:00", "20:00", 5)], 7)}),
        S("罗山路", "迪士尼", {
            "wd": P([("07:30", "09:00", 6.75, {"迪士尼": 6, "嘉定北": 7.5, "花桥": 7.5}),
                     ("09:00", "18:00", 12),
                     ("18:00", "19:00", 6.5, {"迪士尼": 7, "嘉定北": 6, "花桥": 6})], 11),
            "we": P([("08:00", "20:00", 5)], 7)}),
    ],
    "12": [
        S("七莘路", "虹梅路", {
            "wd": P([("07:30", "09:30", 5.5), ("09:30", "16:30", 7),
                     ("16:30", "20:00", 7.5)], 7.5),
            "we": P([("08:00", "19:00", 6)], 9.5)}),
        S("虹梅路", "巨峰路", {
            "wd": P([("07:30", "09:30", 2.75), ("09:30", "16:30", 7),
                     ("16:30", "20:00", 3.75)], 7.5),
            "we": P([("08:00", "19:00", 6)], 9.5)}),
        S("巨峰路", "金海路", {
            "wd": P([("07:30", "09:30", 5.5), ("09:30", "16:30", 7),
                     ("16:30", "20:00", 7.5)], 7.5),
            "we": P([("08:00", "19:00", 6)], 9.5)}),
    ],
    "13": [
        S("金运路", "华鹏路", {
            "wd": P([("07:30", "09:30", 2.75), ("09:30", "17:00", 7),
                     ("17:00", "19:30", 3)], 8),
            "we": P([("08:30", "20:30", 6)], 8),
            "ext": [[1350, 1680, 17.5]]}),
        S("华鹏路", "张江路", {
            "wd": P([("07:30", "09:30", 5.5), ("09:30", "17:00", 7),
                     ("17:00", "19:30", 6)], 8),
            "we": P([("08:30", "20:30", 6)], 8)}),
    ],
    "14": [
        S("封浜", "真新新村", {
            "wd": P([("07:00", "09:30", 6.33, {"桂桥路": 6, "封浜": 6.67}),
                     ("09:30", "16:40", 8.5), ("16:40", "20:00", 8)], 8.5),
            "we": P([("07:00", "21:00", 7)], 8.5)}),
        S("真新新村", "蓝天路", {
            "wd": P([("07:00", "09:30", 3.17, {"桂桥路": 3, "封浜": 3.33}),
                     ("09:30", "16:40", 8.5), ("16:40", "20:00", 4)], 8.5),
            "we": P([("07:00", "21:00", 7)], 8.5)}),
        S("蓝天路", "桂桥路", {
            "wd": P([("07:00", "09:30", 6.67), ("09:30", "16:40", 8.5),
                     ("16:40", "20:00", 8)], 8.5),
            "we": P([("07:00", "21:00", 7)], 8.5)}),
    ],
    "15": [
        S("紫竹高新区", "双柏路", {
            "wd": P([("07:20", "09:20", 7.13, {"顾村公园": 6.75, "紫竹高新区": 7.5}),
                     ("09:20", "16:30", 8), ("16:30", "20:00", 9)], 8.5),
            "we": P([("07:00", "20:20", 7.5)], 9.5)}),
        S("双柏路", "古浪路", {
            "wd": P([("07:20", "09:20", 3.54, {"顾村公园": 3.33, "紫竹高新区": 3.75}),
                     ("09:20", "16:30", 8), ("16:30", "20:00", 4.5)], 8.5),
            "we": P([("07:00", "20:20", 7.5)], 9.5)}),
        S("古浪路", "顾村公园", {
            "wd": P([("07:20", "09:20", 4.46, {"顾村公园": 5.17, "紫竹高新区": 3.75}),
                     ("09:20", "16:30", 8), ("16:30", "20:00", 6)], 8.5),
            "we": P([("07:00", "20:20", 7.5)], 9.5)}),
    ],
    "16": [S("龙阳路", "滴水湖", {
        "wd": P([("07:30", "10:30", 3.5), ("10:30", "16:30", 7.5),
                 ("16:30", "21:30", 4)], 10),
        "we": P([("07:00", "20:30", 6)], 8.5),
    })],
    "17": [
        S("西岑", "淀山湖大道", {
            "wd": P([("07:00", "09:30", 6), ("09:30", "17:00", 10),
                     ("17:00", "20:00", 8)], 9.5),
            "we": P([("07:30", "21:00", 7)], 10.5)}),
        S("淀山湖大道", "虹桥火车站", {
            "wd": P([("07:00", "09:30", 3), ("09:30", "17:00", 10),
                     ("17:00", "20:00", 4)], 9.5),
            "we": P([("07:30", "21:00", 7)], 10.5)}),
    ],
    "18": [
        S("航头", "沈梅路", {
            "wd": P([("07:30", "09:00", 6), ("09:00", "17:00", 8),
                     ("17:00", "19:10", 7)], 10),
            "we": P([("07:00", "21:00", 6.5)], 11.5)}),
        S("沈梅路", "长江南路", {
            "wd": P([("07:30", "09:00", 2.88, {"康文路": 2.75, "航头": 3}),
                     ("09:00", "17:00", 8), ("17:00", "19:10", 3.5)], 10),
            "we": P([("07:00", "21:00", 6.5)], 11.5)}),
        S("长江南路", "康文路", {
            "wd": P([("07:30", "09:00", 4), ("09:00", "17:00", 8),
                     ("17:00", "19:10", 4.67)], 10),
            "we": P([("07:00", "21:00", 6.5)], 11.5)}),
    ],
    "PJ": [S("沈杜公路", "汇臻路", {
        "wd": P([("07:00", "09:00", 4.25), ("09:00", "18:00", 10),
                 ("18:00", "20:00", 5)], 10),
        "we": P([("07:00", "20:00", 10)], 10),
    })],
    "AIR": [S("虹桥2号航站楼", "浦东1号2号航站楼", {
        "wd": P([], 15), "we": P([], 15),
    })],
    "MAG": [S("龙阳路", "浦东1号2号航站楼", {
        "wd": P([("06:45", "07:00", 17.5, {"浦东1号2号航站楼": 15, "龙阳路": 20})], 20),
        "we": P([("06:45", "07:00", 17.5, {"浦东1号2号航站楼": 15, "龙阳路": 20})], 20),
    })],
}

# station -> segment index (first segment containing it wins)
def station_segments(line, segs):
    seqs = []
    for key in (line, line + "B"):
        if key in ROUTE_STATIONS:
            seqs.append(ROUTE_STATIONS[key])
    out = {}
    for idx, seg in enumerate(segs):
        for seq in seqs:
            if seg["from"] in seq and seg["to"] in seq:
                i, j = seq.index(seg["from"]), seq.index(seg["to"])
                lo, hi = min(i, j), max(i, j)
                for st in seq[lo:hi + 1]:
                    out.setdefault(st, idx)
            elif seg["from"] in seq or seg["to"] in seq:
                # branch segment whose far endpoint is the junction
                # on the main line (e.g. L10 branch): take the branch
                # sequence from the present endpoint to its far end
                ep = seg["from"] if seg["from"] in seq else seg["to"]
                i = seq.index(ep)
                part = seq[i:] if i == 0 else seq[:i + 1]
                for st in part:
                    out.setdefault(st, idx)
    return out

lines_out = {}
for line, segs in HEADWAY.items():
    lines_out[line] = {
        "segments": segs,
        "stationSeg": station_segments(line, segs),
    }

# Fri/Sat extended lasts (only where different from the standard last)
last_ext = {}
for (st, line, appdir), vals in CAND.items():
    if "lastExt" in vals and vals["lastExt"] is not None \
            and vals.get("lastExt") != vals.get("last"):
        last_ext.setdefault(line, {}).setdefault(st, {})[appdir] = vals["lastExt"]

short_out = {}
for (line, hdir), sts in SHORT.items():
    short_out.setdefault(line, {})[hdir] = sts
# fixed-departure extras noted on the official page
short_out.setdefault("2", {})["定点班车（虹桥火车站→龙阳路）"] = {
    "虹桥火车站": {"deps": ["23:04", "23:30"]},
    "虹桥2号航站楼": {"deps": ["23:06", "23:32"]},
}
short_out.setdefault("10", {})["定点班车（新江湾城→虹桥火车站）"] = {
    "虹桥火车站": {"deps": ["22:45", "23:00"]},
    "虹桥2号航站楼": {"deps": ["22:46", "23:01"]},
    "虹桥1号航站楼": {"deps": ["22:49", "23:04"]},
}

# Line 16 express (direct) trains: page lists two unlabeled groups;
# stored verbatim, not used by estimates.
express16 = {}
txt16 = (HARVEST / "line-15-16-17-18.md").read_text(encoding="utf-8")
for m in re.finditer(r"(第一组|第二组)往(滴水湖|龙阳路)（\d+班）([^\n]+)", txt16):
    grp = "g1" if m.group(1) == "第一组" else "g2"
    dest = m.group(2)
    body = m.group(3)
    seg_out = {}
    for part in body.split("；"):
        part = part.strip()
        mm = re.match(r"(.+?)(?:发|到)?[：: ]\s*([0-9:、\-]+)$", part)
        if not mm:
            mm = re.match(r"(.+?)\s+([0-9:、\-]+)$", part)
        if mm:
            st = mm.group(1).strip()
            times = [x for x in mm.group(2).split("、") if x and x != "-"]
            times = [f"{int(x.split(':')[0]):02d}:{x.split(':')[1]}" for x in times]
            seg_out[st] = times
    express16.setdefault(grp, {})[dest] = seg_out

headway_doc = {
    "meta": {
        "source": "service.shmetro.com/hcskb (Shanghai Metro official site), transcribed 2026-12-01",
        "note": "Period headways for next-train ESTIMATES only (still labelled as estimates). "
                "Periods are service-day minutes (04:00=240 .. 28:00=1680). "
                "Day sets: wd=Mon-Fri (Mon-Thu when fri exists), fri, we=Sat/Sun, "
                "ext=Fri/Sat extended-operation window. Period entry: [from,to,hw] or "
                "[from,to,hw,{appDir:hw}]. Ranges use midpoints. "
                "lastExt = Fri/Sat extended last trains (sh.json keeps the standard "
                "Sun-Thu lasts). shortDirs = short-turn direction columns that the "
                "app first/last model cannot express; stored for future use.",
    },
    "lines": lines_out,
    "lastExt": last_ext,
    "shortDirs": short_out,
    "express16": express16,
}
(TT / "sh-headway.json").write_text(
    json.dumps(headway_doc, ensure_ascii=False, indent=1) + "\n",
    encoding="utf-8")
print("sh-headway.json written:",
      "lines", len(lines_out),
      "lastExt lines", {k: len(v) for k, v in last_ext.items()},
      "shortDirs", {k: list(v.keys()) for k, v in short_out.items()},
      "express16 groups", list(express16.keys()))
