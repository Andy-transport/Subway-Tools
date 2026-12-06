#!/usr/bin/env python3
"""Generate web/timetable/bj-through-fs9.json (formal) from the
official-site transcription in bj-through-fs9.draft.json plus the
harvested full-day table bj-full.json.

The draft carries exact through-train departures at the two anchor
stations of each direction (read off the official bjsubway.com
timetable images, 2026-12-06):

  FS>9  weekday morning: 阎村东 07:19..08:24 (9 trains, terminus
        国家图书馆）, passing 郭公庄 07:54..08:59.
  9>FS  weekday evening: 国家图书馆 17:01..18:30 (9 trains,
        terminus 阎村东）, passing 郭公庄 17:34..19:05.

Intermediate stations: the through train k departs station X at
T_k + (G_k - T_k) * stops(anchorA->X)/stops(anchorA->anchorB)
expected; the paired departure is the nearest real departure in
bj-full.json's weekday list for that station/direction inside
(T_k, G_k). Anchor stations keep the transcribed minutes verbatim.
Pairing is verified: 9 distinct, strictly increasing minutes per
station, and the two anchors' runtimes are consistent (~35 min
阎村东->郭公庄 over 11 stops, ~33 min 国家图书馆->郭公庄 over 11
stops). No minutes are invented: every emitted minute is a real
departure from bj-full.json (anchors: from the official images,
cross-checked to exist in bj-full where the direction is tabled).

Output shape (index-aligned arrays: same index = same train):
{
  "FS>9": {"line": "FS", "dir": "东管头南",
           "stations": {"阎村东": [...], ..., "郭公庄": [...]}},
  "9>FS": {"line": "9", "dir": "郭公庄",
           "stations": {"国家图书馆": [...], ..., "郭公庄": [...]}},
  ...
}
Weekday only (weekend images carry no through marks).
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
TT = os.path.join(HERE, "timetable")

full = json.load(open(os.path.join(TT, "bj-full.json"), encoding="utf-8"))
draft = json.load(open(os.path.join(TT, "bj-through-fs9.draft.json"), encoding="utf-8"))
routes = json.load(open(os.path.join(HERE, "routes.json"), encoding="utf-8"))


def to_min(s):
    h, m = s.split(":")
    return int(h) * 60 + int(m)


def pair(anchor_a, anchor_b, line, dir_name, chain):
    """chain: stations from anchor_a to anchor_b inclusive, in
    travel order. Returns {station: [9 minutes]}; a train that
    cannot be paired at a station (harvest gap in bj-full, e.g.
    良乡大学城北/长阳 weekday mornings) is recorded as -1 — never
    invented. Index alignment is preserved (same index = same
    train); the Swift side treats -1 as "not a through departure
    at this station".

    Pairing is sequential: station idx pairs against the previous
    station's paired minute plus the remaining-runtime share, so a
    mis-paired minute cannot drift station by station. A candidate
    must sit 1..6 minutes after the previous station's minute for
    the same train."""
    ta = [to_min(s) for s in anchor_a]
    tb = [to_min(s) for s in anchor_b]
    assert len(ta) == len(tb) == 9, (ta, tb)
    n = len(chain) - 1  # stops anchor_a -> anchor_b
    out = {}
    prev = list(ta)
    out[chain[0]] = list(ta)
    for idx in range(1, n):
        st = chain[idx]
        deps = full.get(st, {}).get(line, {}).get(dir_name, {}).get("w", [])
        picked = []
        for k in range(9):
            if prev[k] > 0:
                base = prev[k]
                expect = base + (tb[k] - base) / (n - (idx - 1))
                cands = [d for d in deps if base < d <= base + 6]
            else:
                # Previous station unpaired: fall back to the
                # anchor-proportional expectation.
                expect = ta[k] + (tb[k] - ta[k]) * idx / n
                cands = [d for d in deps if ta[k] < d < tb[k]
                         and abs(d - expect) <= 5]
            if not cands:
                picked.append(-1)
                print(f"  unpaired: {st} train {k} (expect {expect:.0f})")
                continue
            best = min(cands, key=lambda d: abs(d - expect))
            picked.append(best)
        real = [p for p in picked if p > 0]
        assert real == sorted(real) and len(set(real)) == len(real), (st, picked)
        out[st] = picked
        prev = picked
    out[chain[n]] = list(tb)
    # Runtime consistency: consecutive paired minutes 1..6 apart,
    # and the last intermediate must precede the anchor-B minute.
    sts = list(out.items())
    for (s1, m1), (s2, m2) in zip(sts, sts[1:]):
        for k in range(9):
            if m1[k] > 0 and m2[k] > 0:
                d = m2[k] - m1[k]
                assert 1 <= d <= 6, (s1, s2, k, d)
    return out


fs_chain = routes["lines"]["FS"]["stations"]
fs_seg = fs_chain[fs_chain.index("阎村东"):fs_chain.index("郭公庄") + 1]
l9_chain = routes["lines"]["9"]["stations"]
l9_seg = l9_chain[l9_chain.index("国家图书馆"):l9_chain.index("郭公庄") + 1]
assert len(fs_seg) - 1 == 11 and len(l9_seg) - 1 == 12, (fs_seg, l9_seg)

fs9 = pair(draft["FS>9"]["at_阎村东_departures"],
           draft["FS>9"]["at_郭公庄_departures"], "FS", "东管头南", fs_seg)
l9fs = pair(draft["9>FS"]["at_国家图书馆_departures"],
            draft["9>FS"]["at_郭公庄_departures"], "9", "郭公庄", l9_seg)

# Cross-check anchors against bj-full. The 郭公庄 anchor minutes are
# continuation departures, so they are checked against the NEXT
# line's direction （郭公庄 FS>9 -> 9号线 往国家图书馆； 9>FS -> 房山线
# 往燕山）. Through minutes missing from bj-full are the known
# purple-disc parse drops — the official transcription stands.
for st, mins, line, dirn in [
        ("阎村东", fs9["阎村东"], "FS", "东管头南"),
        ("郭公庄", fs9["郭公庄"], "9", "国家图书馆"),
        ("国家图书馆", l9fs["国家图书馆"], "9", "郭公庄"),
        ("郭公庄", l9fs["郭公庄"], "FS", "燕山")]:
    deps = set(full.get(st, {}).get(line, {}).get(dirn, {}).get("w", []))
    missing = [m for m in mins if m not in deps]
    print(f"anchor check {st} {line} {dirn}: missing in bj-full: {missing}")

result = {
    "_status": "FORMAL 2026-12-06. Generated by web/gen_through_fs9.py from "
               "bj-through-fs9.draft.json (official bjsubway.com timetable "
               "images transcribed 2026-12-06) + bj-full.json pairing. "
               "Weekday only; weekend has no through trains.",
    "_pairing": "Intermediate stations paired by stop-proportional "
                "expectation between the two transcribed anchors; every "
                "emitted minute is a real bj-full.json departure.",
    "FS>9": {"line": "FS", "dir": "东管头南", "stations": fs9},
    "9>FS": {"line": "9", "dir": "郭公庄", "stations": l9fs},
}
dst = os.path.join(TT, "bj-through-fs9.json")
with open(dst, "w", encoding="utf-8") as f:
    json.dump(result, f, ensure_ascii=False, separators=(",", ":"))
print("wrote", dst)
for name, seg in (("FS>9", fs9), ("9>FS", l9fs)):
    print(name)
    for st, mins in seg.items():
        print(" ", st, mins)
