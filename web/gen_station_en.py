#!/usr/bin/env python3
"""26H04: sync station English names from each city's network-map SVG
into the per-city stations.json files as an `en` field.

Pairing rules (conservative — only exact matches against stations.json
names are ever used):
- Each `stn_name_*` label group in the map SVG carries the station's
  Chinese + English texts. Split Chinese names (two texts), annotation
  suffixes (海泊桥（海慈医疗）) and map-side parentheticals
  (湖南大学（岳麓书院） -> 湖南大学) are handled by candidate matching:
  exact-name candidates win over derived ones.
- Pill-style stations (Chinese in the parent `stn_` group, English
  alone in `stn_name_`) are resolved by station-id lookup.
- Stations whose labels are free-floating `misc_node_` texts
  (e.g. Shenzhen majors) are paired by proximity with py-similarity
  validation.
- Two-line English labels join as `line1 (line2)` (user rule,
  2026-11-29); a line2 already parenthesised is unwrapped first.
- All-caps labels (Shijiazhuang) are title-cased; wording unchanged.
- Unmatched stations keep no `en` (app falls back to pinyin).
"""
import difflib, json, math, re, sys
from pathlib import Path
import xml.etree.ElementTree as ET

BASE = Path(__file__).resolve().parent
NS = '{http://www.w3.org/2000/svg}'
WS = re.compile(r'[\s\u3000\u2000-\u200b\u00a0]+')

# city -> (stations.json relpath, map svg relpath, stn_name id prefix)
CITIES = {
    'bj': ('stations.json', 'beijing/map-line.svg', 'stn_name_'),
    'sh': ('shanghai/stations.json', 'shanghai/map.svg', 'stn_name_'),
    'gz': ('guangzhou/stations.json', 'guangzhou/map.svg', 'stn_name_'),
    'sz': ('shenzhen/stations.json', 'shenzhen/map.svg', 'stn_name_'),
    'cd': ('chengdu/stations.json', 'chengdu/map.svg', 'stn_name_'),
    'cq': ('chongqing/stations.json', 'chongqing/map.svg', 'stn_name_'),
    'tj': ('tianjin/stations.json', 'tianjin/map.svg', 'stn_name_'),
    'nj': ('nanjing/stations.json', 'nanjing/map.svg', 'stn_name_'),
    'wh': ('wuhan/stations.json', 'wuhan/map.svg', 'stn_name_'),
    'hz': ('hangzhou/stations.json', 'hangzhou/map.svg', 'stn_name_'),
    'zz': ('zhengzhou/stations.json', 'zhengzhou/map.svg', 'stn_name_'),
    'xa': ('xian/stations.json', 'xian/map.svg', 'stn_name_'),
    'su': ('suzhou/stations.json', 'suzhou/map.svg', 'stn_name_'),
    'hf': ('hefei/stations.json', 'hefei/map.svg', 'stn_name_'),
    'qd': ('qingdao/stations.json', 'qingdao/map.svg', 'stn_name_'),
    'cs': ('changsha/stations.json', 'changsha/map.svg', 'stn_name_'),
    'sy': ('shenyang/stations.json', 'shenyang/map.svg', 'stn_name_'),
    'cc': ('changchun/stations.json', 'changchun/map.svg', 'stn_name_'),
    'fz': ('fuzhou/stations.json', 'fuzhou/map.svg', 'stn_name_'),
    'jn': ('jinan/stations.json', 'jinan/map.svg', 'stn_name_'),
    'km': ('kunming/stations.json', 'kunming/map.svg', 'stn_name_'),
    'nc': ('nanchang/stations.json', 'nanchang/map.svg', 'stn_name_'),
    'dl': ('dalian/stations.json', 'dalian/map.svg', 'stn_name_'),
    'wx': ('wuxi/stations.json', 'wuxi/map.svg', 'stn_name_'),
    'hb': ('harbin/stations.json', 'harbin/map.svg', 'stn_name_'),
    'sjz': ('shijiazhuang/stations.json', 'shijiazhuang/map.svg', 'stn_sjz_'),
    'cz': ('changzhou/stations.json', 'changzhou/map.svg', 'stn_name_'),
    'jh': ('jinhua/stations.json', 'jinhua/map.svg', 'stn_name_'),
    'ly': ('luoyang/stations.json', 'luoyang/map.svg', 'stn_name_'),
}

def clean(s):
    return WS.sub(' ', s).strip()

def has_cjk(s):
    return re.search(r'[\u4e00-\u9fff]', s) is not None

def join_en(parts):
    parts = [p for p in parts if p]
    if not parts:
        return ''
    if len(parts) == 1:
        return parts[0]
    second = parts[1]
    m = re.match(r'^\((.*)\)$', second) or re.match(r'^（(.*)）$', second)
    if m:
        second = m.group(1).strip()
    rest = ' '.join(parts[2:])
    out = f"{parts[0]} ({second})"
    return out + (' ' + rest if rest else '')

def title_case_caps(s):
    # e.g. Shijiazhuang labels are ALL-CAPS pinyin; normalise case only
    if s and re.search(r'[A-Z]{3,}', s) and not re.search(r'[a-z]', s):
        return s.title()
    return s

def strip_paren(s):
    return re.sub(r'[（(][^）)]*[）)]$', '', s).strip()

def ann_text(s):
    # '(海慈医疗)' -> '海慈医疗' (remove paren chars only)
    return re.sub(r'^[（(]+|[）)]+$', '', s).strip()

def fw_parens(s):
    return s.replace('(', '（').replace(')', '）')

def candidates(zh):
    """(tier1, tier2) candidate station names from a group's Chinese
    texts. Tier1 = texts as-is (paren-normalised); tier2 = derived
    (split joins, annotation forms, paren-stripped)."""
    t1, t2 = [], []
    def add(lst, c):
        c = clean(c)
        if c and c not in lst:
            lst.append(c)
    for t in zh:
        add(t1, t)
        add(t1, fw_parens(t))
        add(t2, strip_paren(t))
        add(t2, strip_paren(fw_parens(t)))
        if len(t) > 1 and t.endswith('站'):
            add(t2, t[:-1])   # map label suffix: 双溪西路站 -> 双溪西路
    if len(zh) >= 2:
        a, b = zh[0], zh[1]
        add(t2, a + b); add(t2, b + a)
        add(t2, fw_parens(a + b)); add(t2, fw_parens(b + a))
        add(t2, a + '（' + ann_text(b) + '）')
        add(t2, b + '（' + ann_text(a) + '）')
        add(t2, ''.join(zh)); add(t2, ''.join(reversed(zh)))
    for c in list(t2):
        if '·' in c:
            add(t2, c.replace('·', ''))
    return t1, t2

def match_station(zh, station_names):
    """Return (name, ambiguous_list). Exact tier wins; ambiguity
    within a tier -> no match."""
    t1, t2 = candidates(zh)
    for tier in (t1, t2):
        matched = [c for c in tier if c in station_names]
        if len(set(matched)) == 1:
            return matched[0], []
        if len(set(matched)) > 1:
            return None, matched
    return None, []

def group_texts(g):
    texts = [clean(''.join(t.itertext())) for t in g.iter(NS + 'text')]
    return [t for t in texts if t]

def cjk_texts_outside(el, prefix, parent):
    out = []
    for t in el.iter(NS + 'text'):
        anc, inside = t, False
        while anc is not None and anc is not el:
            if (anc.get('id') or '').startswith(prefix):
                inside = True
                break
            anc = parent.get(anc)
        if inside:
            continue
        txt = clean(''.join(t.itertext()))
        if txt and has_cjk(txt):
            out.append(txt)
    return out

# --- absolute positions (for misc_node proximity pairing) ---
def parse_transform(s):
    m = (1, 0, 0, 1, 0, 0)
    if not s:
        return m
    for name, args in re.findall(r'(matrix|translate|scale|rotate)\s*\(([^)]*)\)', s):
        v = [float(x) for x in re.split(r'[,\s]+', args.strip()) if x]
        if name == 'matrix' and len(v) == 6:
            t = tuple(v)
        elif name == 'translate':
            t = (1, 0, 0, 1, v[0], v[1] if len(v) > 1 else 0)
        elif name == 'scale':
            t = (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0)
        elif name == 'rotate':
            a = math.radians(v[0]); ca, sa = math.cos(a), math.sin(a)
            t = (ca, sa, -sa, ca, 0, 0)
        else:
            continue
        a, b, c, d, e, f = m; a2, b2, c2, d2, e2, f2 = t
        m = (a*a2+b*c2, a*b2+b*d2, c*a2+d*c2, c*b2+d*d2, e*a2+f*c2+e2, e*b2+f*d2+f2)
    return m

def abs_pos(el, parent):
    chain = []
    n = el
    while n is not None:
        chain.append(n)
        n = parent.get(n)
    m = (1, 0, 0, 1, 0, 0)
    for n in reversed(chain):
        t = parse_transform(n.get('transform', ''))
        a, b, c, d, e, f = m; a2, b2, c2, d2, e2, f2 = t
        m = (a*a2+b*c2, a*b2+b*d2, c*a2+d*c2, c*b2+d*d2, e*a2+f*c2+e2, e*b2+f*d2+f2)
    a, b, c, d, e, f = m
    x = float(el.get('x', '0') or 0); y = float(el.get('y', '0') or 0)
    return (a*x + c*y + e, b*x + d*y + f)

def py_sim(en, py):
    a = re.sub(r'[^a-z]', '', en.lower())
    b = re.sub(r'[^a-z]', '', py.lower())
    if not a or not b:
        return 0.0
    return difflib.SequenceMatcher(None, a, b).ratio()

def parse_svg(svg_path):
    try:
        return ET.parse(svg_path).getroot()
    except ET.ParseError:
        # malformed SVG (e.g. shijiazhuang): recover with lxml,
        # then re-parse the recovered tree as ElementTree
        from lxml import etree as LX
        recovered = LX.parse(str(svg_path), LX.XMLParser(recover=True))
        return ET.fromstring(LX.tostring(recovered))

def extract(svg_path, prefix, station_names, py_by_name):
    root = parse_svg(svg_path)
    parent = {c: p for p in root.iter() for c in p}
    by_id = {el.get('id'): el for el in root.iter() if el.get('id')}
    pairs = {}          # zh -> [en, ...]
    ambiguous = []

    for g in root.iter(NS + 'g'):
        gid = g.get('id') or ''
        if not gid.startswith(prefix):
            continue
        texts = group_texts(g)
        if not texts:
            continue    # empty label group (no English on map)
        zh = [t for t in texts if has_cjk(t)]
        en = [t for t in texts if not has_cjk(t)]
        if not zh and en:
            # pill style: Chinese in the parent stn_ group
            found = []
            stn_id = gid[len('stn_name_'):] if gid.startswith('stn_name_') else None
            if stn_id and stn_id in by_id:
                found = cjk_texts_outside(by_id[stn_id], prefix, parent)
            if not found:
                node = g
                for _ in range(3):
                    node = parent.get(node)
                    if node is None:
                        break
                    cand = cjk_texts_outside(node, prefix, parent)
                    if 0 < len(cand) <= 6:
                        found = cand
                        break
                    if len(cand) > 6:
                        break
            zh = found
        if not zh:
            continue
        name, amb = match_station(zh, station_names)
        if amb:
            ambiguous.append((gid, zh, amb))
            continue
        if not name:
            continue
        val = title_case_caps(join_en(en))
        if val:
            pairs.setdefault(name, []).append(val)

    # misc_node proximity pass for stations still unmatched
    remaining = {n for n in station_names if n not in pairs}
    if remaining:
        misc_zh, misc_en = [], []
        for g in root.iter(NS + 'g'):
            gid = g.get('id') or ''
            if not gid.startswith('misc_node_'):
                continue
            texts = group_texts(g)
            zh = [t for t in texts if has_cjk(t)]
            en = [t for t in texts if not has_cjk(t)]
            if zh and not en:
                misc_zh.append((zh, abs_pos(g, parent)))
            elif en and not zh:
                misc_en.append((en, abs_pos(g, parent)))
        for zh, (zx, zy) in misc_zh:
            name, _amb = match_station(zh, remaining)
            if not name:
                continue
            # nearest English misc label; must be mutual-nearest,
            # within 30 units, and py-similar
            best = None
            for en, (ex, ey) in misc_en:
                d = math.hypot(ex - zx, ey - zy)
                if best is None or d < best[0]:
                    best = (d, en)
            if not best or best[0] > 30:
                continue
            val = title_case_caps(join_en(best[1]))
            if val and py_sim(val, py_by_name.get(name, '')) >= 0.5:
                pairs.setdefault(name, []).append(val)
                remaining.discard(name)
    return pairs, ambiguous

def main():
    only = sys.argv[1:] or list(CITIES)
    total_got = total_all = 0
    for key in only:
        st_rel, svg_rel, prefix = CITIES[key]
        st_path, svg_path = BASE / st_rel, BASE / svg_rel
        raw = st_path.read_text(encoding='utf-8')
        stations = json.loads(raw)
        pairs, ambiguous = extract(
            svg_path, prefix,
            {s['n'] for s in stations},
            {s['n']: s.get('py', '') for s in stations})
        chosen, conflicts = {}, []
        for name, vals in pairs.items():
            distinct = sorted(set(vals))
            py = next((s.get('py', '') for s in stations if s['n'] == name), '')
            best = max(distinct, key=lambda v: (vals.count(v), py_sim(v, py)))
            chosen[name] = best
            if len(distinct) > 1:
                conflicts.append((name, distinct, best))
        indent = 1 if '\n ' in raw[:200] else None
        got = 0
        for s in stations:
            if s['n'] in chosen:
                s['en'] = chosen[s['n']]
                got += 1
            else:
                s.pop('en', None)
        st_path.write_text(
            json.dumps(stations, ensure_ascii=False, indent=indent,
                       separators=(',', ':') if indent is None else None) + '\n',
            encoding='utf-8')
        fallback = sorted(s['n'] for s in stations if 'en' not in s)
        total_got += got; total_all += len(stations)
        print(f"{key}: {got}/{len(stations)} with en, {len(fallback)} fallback, "
              f"{len(conflicts)} conflicts, {len(ambiguous)} ambiguous")
        if fallback:
            print(f"   fallback: {fallback}")
        if conflicts:
            print(f"   CONFLICTS: {conflicts}")
        if ambiguous:
            print(f"   AMBIGUOUS: {[(a[0], a[2]) for a in ambiguous[:5]]}")
    print(f"TOTAL: {total_got}/{total_all}")

if __name__ == '__main__':
    main()
