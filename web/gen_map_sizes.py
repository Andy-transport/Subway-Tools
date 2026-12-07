#!/usr/bin/env python3
"""Generate per-city line-map download sizes.

The Switch City page shows each city's map size next to its
Download button. The sizes must match the actual files the app
downloads from jsDelivr (web/<dir>/map.svg, Beijing
web/beijing/map-line.svg — same mapping as template.html
mapUrlFor), so they are computed here from the repo files, never
hand-typed.

Outputs:
  - web/map-sizes.json        {cityKey: bytes} — bundled into the
                              app by build.sh, read by the native
                              Settings city page.
  - the MAP_SIZES block in web/template.html (between the
    MAP_SIZES_START / MAP_SIZES_END markers) — read by the web
    city page.

build.sh runs this before build_offline.py, so a rebuilt map.svg
can never ship with a stale size. Run manually after replacing a
map file:  python3 web/gen_map_sizes.py
"""
import json
import os
import re
import sys

WEB = os.path.dirname(os.path.abspath(__file__))

# city key -> map file relative to web/ (mirrors mapUrlFor).
MAP_FILES = {
    "bj": "beijing/map-line.svg",
    "sy": "shenyang/map.svg", "sh": "shanghai/map.svg",
    "hb": "harbin/map.svg", "dl": "dalian/map.svg",
    "jh": "jinhua/map.svg", "cz": "changzhou/map.svg",
    "cq": "chongqing/map.svg", "cc": "changchun/map.svg",
    "sz": "shenzhen/map.svg", "cd": "chengdu/map.svg",
    "qd": "qingdao/map.svg", "sjz": "shijiazhuang/map.svg",
    "tj": "tianjin/map.svg", "wx": "wuxi/map.svg",
    "ly": "luoyang/map.svg", "dg": "dongguan/map.svg",
    "ty": "taiyuan/map.svg", "nt": "nantong/map.svg",
    "lz": "lanzhou/map.svg", "hhht": "hohhot/map.svg",
    "tz": "taizhou/map.svg", "hk": "hongkong/map.svg", "xz": "xuzhou/map.svg", "xm": "xiamen/map.svg", "wuhu": "wuhu/map.svg", "wz": "wenzhou/map.svg", "wlmq": "urumqi/map.svg", "sx": "shaoxing/map.svg", "nb": "ningbo/map.svg", "nn": "nanning/map.svg", "gy": "guiyang/map.svg", "fs": "foshan/map.svg", "chuzhou": "chuzhou/map.svg", "mo": "macau/map.svg", "kh": "kaohsiung/map.svg", "tp": "taipei/map.svg", "tyu": "taoyuan/map.svg", "tc": "taichung/map.svg", "gz": "guangzhou/map.svg",
    "nj": "nanjing/map.svg", "wh": "wuhan/map.svg",
    "hz": "hangzhou/map.svg", "zz": "zhengzhou/map.svg",
    "xa": "xian/map.svg", "su": "suzhou/map.svg",
    "hf": "hefei/map.svg", "jn": "jinan/map.svg",
    "cs": "changsha/map.svg", "fz": "fuzhou/map.svg",
    "km": "kunming/map.svg", "nc": "nanchang/map.svg",
}

def main():
    sizes = {}
    for key, rel in MAP_FILES.items():
        path = os.path.join(WEB, rel)
        if not os.path.exists(path):
            print("ERROR: missing map file %s" % rel, file=sys.stderr)
            sys.exit(1)
        sizes[key] = os.path.getsize(path)

    with open(os.path.join(WEB, "map-sizes.json"), "w") as f:
        json.dump(sizes, f, indent=1, sort_keys=True)
        f.write("\n")

    tpl_path = os.path.join(WEB, "template.html")
    with open(tpl_path, encoding="utf-8") as f:
        tpl = f.read()
    block = "/* MAP_SIZES_START */\n" + \
        "\t\t\tvar MAP_SIZES = " + json.dumps(sizes, sort_keys=True) + ";\n" + \
        "\t\t\t/* MAP_SIZES_END */"
    new, n = re.subn(r"/\* MAP_SIZES_START \*/.*?/\* MAP_SIZES_END \*/",
                     lambda m: block, tpl, count=1, flags=re.S)
    if n != 1:
        print("ERROR: MAP_SIZES markers not found in template.html",
              file=sys.stderr)
        sys.exit(1)
    if new != tpl:
        with open(tpl_path, "w", encoding="utf-8") as f:
            f.write(new)
    print("map sizes: %d cities, total %d bytes" %
          (len(sizes), sum(sizes.values())))

if __name__ == "__main__":
    main()
