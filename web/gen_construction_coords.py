#!/usr/bin/env python3
"""Pack harvested construction-line station coordinates for the
48城建设地图 (RealMapView planOverlay).

Source: per-city harvest files (default
~/workspace/proactivity/construction-coords/<city>.json, 37 cities,
2026-12-20). Formats vary by harvest batch:
  - dict with "lines" (most) or "projects" (bj)
  - top-level list of line objects (gz/hf/hk/nb/sh/sz/tj/wlmq/wx/xm)
  - station name under "name" or "station"; longitude under
    "lon" or "lng" (bj and the anchors batch carry both)
Coordinates are WGS-84 (OSM station/construction features,
Wikidata P625, or the existing latlng interchange tables);
stations with no real source keep lat/lon null. Nothing is
interpolated here: a null stays null, and the map draws only
segments whose two adjacent stations both carry coordinates,
breaking the line at every gap.

Output: web/construction-coords/construction-<city>.json, one
compact file per city (loaded per city, like web/track/):
  {"city": "sy", "lines": [{"line": "6号线一期",
    "segment": "鸭绿江北街—沙柳路",
    "stations": [["鸭绿江北街", null, null],
                 ["北塔", 41.831067, 123.449327], ...]}]}
Station tuples are [name, lat, lon], coords rounded to 6 dp.
"anchors" (existing-station endpoints recorded beside the
station list) are NOT packed: their position in the order is
not recorded (some sit at the head, some at the tail), so
connecting them could draw a wrong segment.

Exclusions (already drawn / standing removal — packing them
would double-draw or resurrect a removed line):
  - bj 22号线: drawn from BjPlanData.geoCoords already.
  - bj 京雄快线: standing removal from the geographic map.
  - bj 大兴机场线北延 （草桥—丽泽商务区）: already drawn as
    part of the 大兴机场线 display stations.
Stations flagged approx (interpolated, bj 22/京雄 only) are
packed as null so no interpolated point can ever draw.

Usage: python3 web/gen_construction_coords.py [source-dir]
Prints per-city drawable segment counts (adjacent pairs with
both coordinates present and not identical).
"""
import json
import os
import sys

SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/workspace/proactivity/construction-coords")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   "construction-coords")

# (city, line-name substring) pairs never packed, see docstring.
EXCLUDE = [("bj", "22号线"), ("bj", "京雄快线"),
           ("bj", "大兴机场线北延")]


def lines_of(data):
    if isinstance(data, list):
        return data
    return data.get("lines") or data.get("projects") or []


def station_tuple(s):
    name = s.get("name") or s.get("station") or ""
    lat = s.get("lat")
    lon = s.get("lon", s.get("lng"))
    if s.get("approx") or lat is None or lon is None:
        return [name, None, None]
    return [name, round(float(lat), 6), round(float(lon), 6)]


def drawable(stations):
    n = 0
    for a, b in zip(stations, stations[1:]):
        if (a[1] is not None and b[1] is not None
                and (a[1], a[2]) != (b[1], b[2])):
            n += 1
    return n


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for fn in sorted(os.listdir(SRC)):
        if not fn.endswith(".json"):
            continue
        city = fn[:-5]
        with open(os.path.join(SRC, fn), encoding="utf-8") as f:
            src_lines = lines_of(json.load(f))
        lines = []
        for line in src_lines:
            name = line.get("line") or ""
            if any(c == city and sub in name
                   for c, sub in EXCLUDE):
                continue
            stations = [station_tuple(s)
                        for s in line.get("stations") or []]
            entry = {"line": name, "stations": stations}
            if line.get("segment"):
                entry = {"line": name,
                         "segment": line["segment"],
                         "stations": stations}
            lines.append(entry)
        packed = {"city": city, "lines": lines}
        out_path = os.path.join(
            OUT, "construction-%s.json" % city)
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(packed, f, ensure_ascii=False,
                      separators=(",", ":"))
            f.write("\n")
        segs = sum(drawable(l["stations"]) for l in lines)
        total += segs
        print("%s lines=%d drawable-segments=%d bytes=%d"
              % (city, len(lines), segs,
                 os.path.getsize(out_path)))
    print("TOTAL drawable-segments=%d" % total)


if __name__ == "__main__":
    main()
