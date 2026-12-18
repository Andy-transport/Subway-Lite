#!/usr/bin/env python3
"""All-city real track geometry (user 2026-12-13 「全部更换」).

Extends gen_track_geo.py (Beijing+Shanghai hand map) to every
supported city via auto relation matching (line_map=None):
stop-name overlap + median pin offset inside the province
extract. Source: OpenStreetMap France province extracts
https://download.openstreetmap.fr/extracts/asia/china/<prov>.osm.pbf
Data © OpenStreetMap contributors, ODbL 1.0. Attribution lives
in the privacy policy + third-party list, NOT on the map
(user 2026-12-13).

Usage: python3 web/gen_track_all.py <extract_dir> [city_key ...]
Extracts are <prov>.osm.pbf in extract_dir (downloaded by the
caller; md5 sidecars checked there). Writes
web/track/track-<key>.json per city + prints the report.
Cities/lines with no usable OSM relation are reported, never
fabricated; they keep the Catmull-Rom smoothing fallback.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_track_geo import ROOT, Extract, build_city

# key -> (province extract, routes dir). bj/sh keep their
# hand-mapped files from gen_track_geo.py and are skipped here.
CITIES = {
    "sy": ("liaoning", "web/shenyang"), "dl": ("liaoning", "web/dalian"),
    "hb": ("heilongjiang", "web/harbin"),
    "jh": ("zhejiang", "web/jinhua"), "hz": ("zhejiang", "web/hangzhou"),
    "tz": ("zhejiang", "web/taizhou"), "sx": ("zhejiang", "web/shaoxing"),
    "nb": ("zhejiang", "web/ningbo"), "wz": ("zhejiang", "web/wenzhou"),
    "cz": ("jiangsu", "web/changzhou"), "nj": ("jiangsu", "web/nanjing"),
    "su": ("jiangsu", "web/suzhou"), "wx": ("jiangsu", "web/wuxi"),
    "nt": ("jiangsu", "web/nantong"), "xz": ("jiangsu", "web/xuzhou"),
    "cq": ("chongqing", "web/chongqing"),
    "cc": ("jilin", "web/changchun"),
    "sz": ("guangdong", "web/shenzhen"), "gz": ("guangdong", "web/guangzhou"),
    "dg": ("guangdong", "web/dongguan"), "fs": ("guangdong", "web/foshan"),
    "cd": ("sichuan", "web/chengdu"),
    "qd": ("shandong", "web/qingdao"), "jn": ("shandong", "web/jinan"),
    "sjz": ("hebei", "web/shijiazhuang"),
    "tj": ("tianjin", "web/tianjin"),
    "ly": ("henan", "web/luoyang"), "zz": ("henan", "web/zhengzhou"),
    "ty": ("shanxi", "web/taiyuan"),
    "lz": ("gansu", "web/lanzhou"),
    "hhht": ("inner_mongolia", "web/hohhot"),
    "hf": ("anhui", "web/hefei"), "wuhu": ("anhui", "web/wuhu"),
    "chuzhou": ("anhui", "web/chuzhou"),
    "wh": ("hubei", "web/wuhan"),
    "xa": ("shaanxi", "web/xian"),
    "cs": ("hunan", "web/changsha"),
    "fz": ("fujian", "web/fuzhou"), "xm": ("fujian", "web/xiamen"),
    "km": ("yunnan", "web/kunming"),
    "nc": ("jiangxi", "web/nanchang"),
    "hk": ("hong_kong", "web/hongkong"),
    "wlmq": ("xinjiang", "web/urumqi"),
    "nn": ("guangxi", "web/nanning"),
    "gy": ("guizhou", "web/guiyang"),
    "mo": ("macau", "web/macau"),
}

META = {
    "source": "OpenStreetMap contributors (ODbL 1.0), "
              "https://www.openstreetmap.org/copyright",
    "extract": "download.openstreetmap.fr province extracts, "
               "2026-12-09 snapshot",
    "datum": "WGS-84 (same as latlng-*.json); display converts "
             "to GCJ-02 in RealMapView",
    "generator": "web/gen_track_all.py (auto relation match)",
}


def main():
    extract_dir = sys.argv[1]
    keys = sys.argv[2:] or sorted(CITIES)
    keys.sort(key=lambda k: CITIES[k][0])
    ex_cache = {}
    for code in keys:
        prov, routes_dir = CITIES[code]
        pbf = os.path.join(extract_dir, f"{prov}.osm.pbf")
        if not os.path.exists(pbf):
            print(f"==== {code}: MISSING EXTRACT {pbf}", flush=True)
            continue
        if prov not in ex_cache:
            ex_cache = {prov: Extract(pbf)}
        lines, report = build_city(
            code, pbf, f"{routes_dir}/routes.json",
            f"web/latlng/latlng-{code}.json", None,
            ex=ex_cache[prov])
        print(f"==== {code} ({prov})")
        print("\n".join(report))
        dst = os.path.join(ROOT, "web", "track", f"track-{code}.json")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "w", encoding="utf-8") as f:
            json.dump({"city": code, "meta": META, "lines": lines},
                       f, ensure_ascii=False, separators=(",", ":"))
        print(f"wrote {dst} {os.path.getsize(dst)} bytes, "
              f"{len(lines)} lines")


if __name__ == "__main__":
    main()
