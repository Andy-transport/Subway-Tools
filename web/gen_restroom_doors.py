#!/usr/bin/env python3
"""Build web/restroom-doors-bj.json from web/station-info/bj.json 卫生间 facility text."""
import json, re
from collections import defaultdict

WEB = "/home/hatch/workspace/metro-ios-native/web"

FORM = {
    "1": (6, 4, "6准B"), "2": (6, 4, "6准B"), "3": (4, 5, "4A"),
    "4": (6, 4, "6B"), "5": (6, 4, "6B"), "6": (8, 4, "8B"),
    "7": (8, 4, "8B"), "8": (6, 4, "6B"), "9": (6, 4, "6B"),
    "10": (6, 4, "6B"), "11": (4, 5, "4A"), "12": (4, 5, "4A"),
    "13": (6, 4, "6B"), "14": (6, 5, "6A"), "15": (6, 4, "6B"),
    "16": (8, 5, "8A"), "17": (8, 5, "8A"),
    "18": (6, 4, "6准B（china-emu作8B，与维基冲突，按6B）"),
    "19": (8, 5, "8A"), "CP": (6, 4, "6B"), "FS": (6, 4, "6B"),
    "YZ": (6, 4, "6B"), "YF": (4, 4, "4B"),
    "AP": (4, 2, "4LA，每节2对车门"),
    "S1": (6, None, "6节磁浮，每节门数未核实"),
    "XJ": (5, None, "5模块有轨电车，每侧门数未核实"),
    "T1": (5, None, "5模块有轨电车，每侧门数未核实"),
    "DAX": (None, 2, "4D/8D混跑，每节2门，编组不一"),
}

routes = json.load(open(f"{WEB}/routes.json"))["lines"]
st_lines = defaultdict(list)
line_stations = {}
for lk, lv in routes.items():
    line_stations[lk] = lv["stations"]
    for s in lv["stations"]:
        st_lines[s].append(lk)

NAME2KEY = {lv["name"]: lk for lk, lv in routes.items()}
NAME2KEY.update({
    "1号线八通线": "1", "1号线-八通线": "1", "八通线": "1",
    "4号线大兴线": "4", "大兴线": "4", "S1线": "S1", "西郊线": "XJ",
    "亦庄线": "YZ", "亦庄T1线": "T1", "亦庄新城T1线": "T1",
    "昌平线": "CP", "房山线": "FS", "燕房线": "YF",
    "首都机场线": "AP", "机场线": "AP", "大兴机场线": "DAX",
})

def total_doors(lk):
    cars, dpc, _ = FORM.get(lk, (None, None, ""))
    return cars * dpc if cars and dpc else None

DEST_RE = re.compile(r"开往([^方向，,；;、（）()]+?)(?:方向|车头|车尾|中部|$)")

def dest_candidates(dest, station):
    if not dest:
        return []
    dest = dest.strip()
    cands = []
    for l in st_lines.get(station, []):
        sts = line_stations[l]
        if dest in sts or dest.rstrip("站") in sts or any(s.startswith(dest) for s in sts):
            cands.append(l)
    return cands

def split_segments(body):
    parts = [p.strip() for p in re.split("[；;]", body) if p.strip()]
    fixed = []
    for p in parts:
        if fixed and fixed[-1].endswith("方") and p.startswith("向"):
            fixed[-1] = fixed[-1] + p
        else:
            fixed.append(p)
    out = []
    for p in fixed:
        subs = [s.strip() for s in p.split("、") if s.strip()]
        if len(subs) > 1 and sum(1 for s in subs if ("开往" in s or "车头" in s or "车尾" in s)) >= 2:
            out.extend(subs)
        else:
            out.append(p)
    return out

def parse_prefix(seg):
    m = re.match(r"^（?\(?([^：:（）()]{1,14}?(?:号线|线))）?\)?\s*[：:]?\s*(.*)$", seg)
    if m and (":" in seg[:16] or "：" in seg[:16] or seg[0] in "（("):
        name = m.group(1).strip()
        if name in NAME2KEY:
            return NAME2KEY[name], m.group(2)
        mm = re.match(r"^(\d+)号线", name)
        if mm and mm.group(1) in FORM:
            return mm.group(1), m.group(2)
    return None, seg

def parse_position(seg):
    if seg.strip() == "/":
        return "none", None, None
    if "改造封闭" in seg or "封闭" in seg and "卫生间" not in seg:
        return "closed", None, None
    dm = DEST_RE.search(seg)
    dest = dm.group(1).strip() if dm else None
    em = re.search(r"(\d+)\s*门", seg)
    if em and ("站台" in seg or dest):
        return "door", dest, int(em.group(1))
    if "车头" in seg:
        return "head", dest, None
    if "车尾" in seg:
        return "tail", dest, None
    if "中部" in seg and ("站台" in seg or dest):
        return "mid", dest, None
    if "厅" in seg or "通道" in seg:
        return "concourse", dest, None
    if "站台" in seg:
        return "platform_other", dest, None
    return "other", dest, None

info = json.load(open(f"{WEB}/station-info/bj.json"))

# Manual overrides after reading raw text (station, raw segment) -> (line, dest)
OVERRIDES = {
    ("东坝北", "上行车头"): ("3", "东坝北"),          # follows 3号线下行 segment; 12号线 pair follows
    ("新宫", "开往新宫方向车头（付费区）"): ("19", "新宫"),  # paired with 开往牡丹园方向车尾 (19 termini)
    ("草桥", "开往草桥方向车头（付费区）"): ("DAX", "草桥"),  # inbound DAX trains terminate at 草桥
}
out_stations = {}
unresolved = []
stats = defaultdict(int)

for st, v in info.items():
    facs = [f for f in v.get("facilities", []) if f.startswith("卫生间")]
    if not facs:
        continue
    segs = []
    for f in facs:
        body = f.split("：", 1)[1] if "：" in f else ""
        segs.extend(split_segments(body))

    # first pass: parse prefix/position; collect dest candidates
    parsed = []
    for seg in segs:
        lk, rest = parse_prefix(seg)
        kind, dest, edoor = parse_position(rest)
        if (st, seg) in OVERRIDES:
            lk, dest = OVERRIDES[(st, seg)]
        gm = re.search(r"[（(](男卫|女卫)[）)]", seg)
        parsed.append({"lk": lk, "kind": kind, "dest": dest, "door": edoor,
                       "raw": seg, "note": gm.group(1) if gm else None,
                       "cands": dest_candidates(dest, st) if lk is None else [lk]})
    # resolve lines: unique candidate wins; pair heuristic: prefer line chosen by sibling segment
    chosen = set()
    for p in parsed:
        if p["lk"]:
            chosen.add(p["lk"])
        elif len(p["cands"]) == 1:
            p["lk"] = p["cands"][0]
            chosen.add(p["lk"])
    for p in parsed:
        if p["lk"] is None:
            inter = [c for c in p["cands"] if c in chosen]
            if len(inter) == 1:
                p["lk"] = inter[0]
            elif len(st_lines.get(st, [])) == 1:
                p["lk"] = st_lines[st][0]

    per_line = defaultdict(list)
    station_concourse = []
    for p in parsed:
        if p["kind"] == "none":
            per_line["__none__"].append(p)
        elif p["kind"] == "closed":
            per_line["__closed__"].append(p)
        elif p["lk"] is None:
            if p["kind"] in ("concourse", "platform_other", "other"):
                station_concourse.append(p)
            else:
                unresolved.append((st, p["raw"]))
                stats["unresolved_seg"] += 1
        else:
            per_line[p["lk"]].append(p)

    st_out = {}
    if station_concourse:
        st_out["__concourse__"] = [{"position": p["raw"], "door": None,
                                    "basis": "站厅层位置（未标注线路），无法定车门",
                                    "confidence": "position-only"} for p in station_concourse]
        stats["concourse_seg"] += len(station_concourse)
    for lk, items in per_line.items():
        if lk == "__none__":
            st_out["__none__"] = True
            stats["station_none"] += 1
            continue
        if lk == "__closed__":
            st_out["__closed__"] = True
            stats["station_closed"] += 1
            continue
        td = total_doors(lk)
        dirs = {}
        concourse_items = []
        for it in items:
            if it["kind"] in ("concourse", "platform_other", "other"):
                concourse_items.append(it)
                continue
            dest = it["dest"] or "?"
            if it["kind"] == "door":
                door, conf = it["door"], "high"
                pos = f"站台{it['door']}门处（原文标注）"
            elif it["kind"] == "head":
                door = 1 if td else None
                conf = "high" if td else "position-only"
                pos = "站台车头端"
            elif it["kind"] == "tail":
                door = td
                conf = "high" if td else "position-only"
                pos = "站台车尾端"
            elif it["kind"] == "mid":
                door = td // 2 if td else None
                conf = "medium" if td else "position-only"
                pos = "站台中部"
            else:
                continue
            entry = {"door": door, "position": pos,
                     "basis": f"station-info原文「{it['raw']}」",
                     "confidence": conf}
            if it["note"]:
                entry["note"] = it["note"]
            if dest in dirs:
                prev = dirs[dest]
                if isinstance(prev, list):
                    prev.append(entry)
                else:
                    dirs[dest] = [prev, entry]
            else:
                dirs[dest] = entry
        # mirror derivation when exactly one direction stated
        stated = [d for d in dirs if d != "?"]
        if td and len(stated) == 1:
            d0 = stated[0]
            e0 = dirs[d0]
            if isinstance(e0, dict) and e0["door"] is not None:
                if routes[lk].get("loop"):
                    sts = line_stations[lk]
                    i_st, i_d = sts.index(st), None
                    for i, s in enumerate(sts):
                        if s == d0 or s.startswith(d0):
                            i_d = i
                            break
                    if i_d is not None:
                        fwd = (i_d - i_st) % len(sts) <= len(sts) // 2
                        other = "内环" if fwd else "外环"  # routes list order = 外环
                        mdoor = td + 1 - e0["door"]
                        mpos = {"站台车头端": "站台车尾端", "站台车尾端": "站台车头端"}.get(e0["position"], f"站台{mdoor}门处")
                        dirs[other] = {"door": mdoor, "position": mpos,
                                       "basis": f"镜像推导：与开往{d0}方向同一站台端（环线反方向）",
                                       "confidence": "medium"}
                        stats["mirror_derived"] += 1
                else:
                    termini = [line_stations[lk][0], line_stations[lk][-1]]
                    sts = line_stations[lk]
                    i_st = sts.index(st)
                    i_d = next((i for i, s in enumerate(sts) if s == d0 or s.startswith(d0)), None)
                    if d0 == termini[0]:
                        other = termini[1]
                    elif d0 == termini[1]:
                        other = termini[0]
                    elif i_d is not None:
                        other = termini[1] if i_d < i_st else termini[0]
                    else:
                        other = None
                    if other and other != d0:
                        mdoor = td + 1 - e0["door"]
                        mpos = {"站台车头端": "站台车尾端", "站台车尾端": "站台车头端"}.get(e0["position"], f"站台{mdoor}门处")
                        dirs[other] = {"door": mdoor, "position": mpos,
                                       "basis": f"镜像推导：与开往{d0}方向同一站台端（原文仅标注{d0}方向）",
                                       "confidence": "medium"}
                        stats["mirror_derived"] += 1
        line_out = {}
        if dirs:
            line_out["directions"] = dirs
        if concourse_items:
            line_out["concourse"] = [{"position": it["raw"], "door": None,
                                      "basis": "站厅层位置，无法定车门",
                                      "confidence": "position-only"} for it in concourse_items]
            stats["concourse_seg"] += len(concourse_items)
        if line_out:
            st_out[lk] = line_out
    if st_out:
        out_stations[st] = st_out

door_stations = posonly_stations = 0
for st, so in out_stations.items():
    has_door = has_pos = False
    for lk, lo in so.items():
        if lk.startswith("__"):
            if lk == "__concourse__":
                has_pos = True
            continue
        for d, e in lo.get("directions", {}).items():
            for x in (e if isinstance(e, list) else [e]):
                if x["door"] is not None:
                    has_door = True
                else:
                    has_pos = True
        if lo.get("concourse"):
            has_pos = True
    if has_door:
        door_stations += 1
    elif has_pos:
        posonly_stations += 1

missing = [s for s in st_lines if s not in info]
result = {
    "city": "bj",
    "updated": "2026-12-06",
    "description": "卫生间最近车门：乘客在该站下车时离卫生间最近的车门号，按线路/方向区分",
    "rule": ("车门号按列车运行方向从车头数起（1=车头第一扇门，依据维基百科《北京地铁车辆》"
             "「1车在前，尾车在后」及既有 transfer-doors 镜像对惯例）。站台层卫生间位于"
             "「开往X方向车头」→ X 方向车门 1；「车尾」→ 该线全列车门总数；「中部」→ 中间门（近似）。"
             "原文仅标注一个方向时，反方向按同一站台端镜像推导（confidence=medium）；环线反方向记内环/外环"
             "（routes.json 站序为外环方向）。站厅层/出入口通道位置无法定车门，只记位置。"
             "S1线/西郊线/亦庄T1/大兴机场线每节门数或编组未核实，只记位置。"),
    "source": "web/station-info/bj.json 卫生间设施原文（北京地铁/京港地铁官网站点服务设施口径）",
    "formations": {k: {"cars": v[0], "doorsPerCar": v[1],
                       "totalDoors": (v[0] * v[1] if v[0] and v[1] else None),
                       "note": v[2]} for k, v in FORM.items()},
    "stations": out_stations,
    "missingStations": missing,
}
with open(f"{WEB}/restroom-doors-bj.json", "w", encoding="utf-8") as f:
    json.dump(result, f, ensure_ascii=False, indent=1)

print("stations with entries:", len(out_stations))
print("stations with >=1 derived door:", door_stations)
print("stations position-only:", posonly_stations)
print("mirror derived:", stats["mirror_derived"])
print("concourse segments:", stats["concourse_seg"])
print("unresolved:", stats["unresolved_seg"])
for u in unresolved:
    print("UNRESOLVED:", u)
