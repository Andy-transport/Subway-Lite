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
stations with no real source are ESTIMATED (user
2026-12-20 「缺坐标就估计」): same-name operating-station
coords from web/latlng/latlng-<city>.json anchor first
(real, unflagged); interior gaps interpolate linearly by
station index between real anchors; ends extrapolate along
the nearest anchor pair (step capped); a line with one
anchor extends away from the city centroid; a line with
none seeds at the centroid. Estimated tuples carry a 4th
element 1 so the app labels them 估算 — never present an
estimated point as a real coordinate.

Output: web/construction-coords/construction-<city>.json, one
compact file per city (loaded per city, like web/track/):
  {"city": "sy", "lines": [{"line": "6号线一期",
    "segment": "鸭绿江北街—沙柳路",
    "stations": [["鸭绿江北街", null, null],
                 ["北塔", 41.831067, 123.449327], ...]}]}
Station tuples are [name, lat, lon] or [name, lat, lon, 1]
(1 = estimated), coords rounded to 6 dp.
"anchors" (existing-station endpoints recorded beside the
station list) are NOT packed: their position in the order is
not recorded (some sit at the head, some at the tail), so
connecting them could draw a wrong segment.

Exclusions (already drawn / standing removal — packing them
would double-draw or resurrect a removed line):
  - bj 22号线: drawn from BjPlanData.geoCoords already.
  - bj 京雄快线: packed since user 2026-12-20 「京雄也画」
    (昝岗 branch station dropped from main-line order).
  - bj 大兴机场线北延 （草桥—丽泽商务区）: already drawn as
    part of the 大兴机场线 display stations.
Stations flagged approx in the harvest count as missing
and go through the same flagged estimation.

Usage: python3 web/gen_construction_coords.py [source-dir]
Prints per-city drawable segment counts (adjacent pairs with
both coordinates present and not identical).
"""
import json
import math
import os
import sys

SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/workspace/proactivity/construction-coords")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   "construction-coords")

# (city, line-name substring) pairs never packed, see docstring.
EXCLUDE = [("bj", "22号线"), ("bj", "大兴机场线北延")]


EXTRA_BJ = [
    ("13号线改造拆分（远期）", "马连洼—东直门",
     ["马连洼", "上地软件园", "东北旺", "龙泽西", "龙泽",
      "回龙观", "霍营", "立水桥", "北苑", "望京西", "芍药居",
      "光熙门", "柳芳", "东直门"]),
    ("18号线改造拆分（远期）", "车公庄—天通苑东",
     ["车公庄", "西直门", "大钟寺", "知春路", "五道口", "上地",
      "清河站", "西二旗", "龙泽", "回龙观西大街", "文华路",
      "回龙观东大街", "霍营东", "天通苑", "太平庄", "天通苑东"]),
]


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


def latlng_table(city):
    path = os.path.join(os.path.dirname(OUT), "latlng",
                        "latlng-%s.json" % city)
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


# City-centre seeds where the latlng table is empty
# (mo): estimation only, every point flagged.
CITY_SEED = {"mo": (22.1987, 113.5439)}


def estimate(stations, table, city=""):
    """Fill missing coords, flagging estimates with a 4th
    element 1. Real anchors: harvested coords, then
    same-name operating-station coords (unflagged)."""
    pts = []
    for name, lat, lon in stations:
        if lat is None and name in table:
            v = table[name]
            if isinstance(v, (list, tuple)) and len(v) >= 2:
                lat, lon = round(float(v[0]), 6), round(float(v[1]), 6)
        pts.append([name, lat, lon])
    anchors = [i for i, p in enumerate(pts) if p[1] is not None]
    if len(pts) < 2:
        if pts and pts[0][1] is None and table:
            vals = [v for v in table.values()
                    if isinstance(v, (list, tuple))
                    and len(v) >= 2]
            if vals:
                pts[0][1] = round(sum(float(v[0]) for v in vals)
                                  / len(vals), 6)
                pts[0][2] = round(sum(float(v[1]) for v in vals)
                                  / len(vals), 6)
                pts[0].append(1)
        return pts
    vals = [v for v in table.values()
            if isinstance(v, (list, tuple)) and len(v) >= 2]
    if vals:
        clat = sum(float(v[0]) for v in vals) / len(vals)
        clon = sum(float(v[1]) for v in vals) / len(vals)
    elif anchors:
        clat, clon = pts[anchors[0]][1], pts[anchors[0]][2]
    elif city in CITY_SEED:
        clat, clon = CITY_SEED[city]
    else:
        return pts  # no anchor, no city table: cannot place
    step_deg = 0.011  # ~1.2 km typical station spacing
    if not anchors:
        # Seed at centroid, gentle NE run, all estimated.
        for i, p in enumerate(pts):
            d = i - (len(pts) - 1) / 2
            p[1] = round(clat + d * step_deg * 0.5, 6)
            p[2] = round(clon + d * step_deg, 6)
            p.append(1)
        return pts
    if len(anchors) == 1:
        a = anchors[0]
        alat, alon = pts[a][1], pts[a][2]
        dx, dy = alon - clon, alat - clat
        norm = math.hypot(dx, dy) or 1.0
        ux, uy = dx / norm, dy / norm
        if norm < 1e-9:
            ux, uy = 1.0, 0.5
        for i, p in enumerate(pts):
            if p[1] is None:
                d = i - a
                p[1] = round(alat + uy * step_deg * d, 6)
                p[2] = round(alon + ux * step_deg * d, 6)
                p.append(1)
        return pts
    # Interior: linear by index between anchors.
    for lo, hi in zip(anchors, anchors[1:]):
        for i in range(lo + 1, hi):
            t = (i - lo) / (hi - lo)
            pts[i][1] = round(pts[lo][1] + (pts[hi][1] - pts[lo][1]) * t, 6)
            pts[i][2] = round(pts[lo][2] + (pts[hi][2] - pts[lo][2]) * t, 6)
            pts[i].append(1)
    # Ends: extrapolate nearest anchor-pair direction,
    # per-station step capped so a long gap cannot fling
    # the terminus across the city.
    def extrapolate(edge, near, far):
        gap = near - far  # signed: step per +1 station index
        dlat = (pts[near][1] - pts[far][1]) / gap
        dlon = (pts[near][2] - pts[far][2]) / gap
        norm = math.hypot(dlat, dlon)
        cap = 0.018
        if norm > cap:
            dlat, dlon = dlat * cap / norm, dlon * cap / norm
        elif norm < 1e-9:
            dlat, dlon = step_deg * 0.5, step_deg
        for i in edge:
            d = i - near
            pts[i][1] = round(pts[near][1] + dlat * d, 6)
            pts[i][2] = round(pts[near][2] + dlon * d, 6)
            pts[i].append(1)
    extrapolate(range(anchors[0] - 1, -1, -1),
                anchors[0], anchors[1])
    extrapolate(range(anchors[-1] + 1, len(pts)),
                anchors[-1], anchors[-2])
    return pts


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
            raw = [station_tuple(s)
                   for s in line.get("stations") or []]
            if city == "bj" and "京雄快线" in name:
                raw = [s for s in raw if s[0] != "昝岗"]
            stations = estimate(raw, latlng_table(city), city)
            entry = {"line": name, "stations": stations}
            if line.get("segment"):
                entry = {"line": name,
                         "segment": line["segment"],
                         "stations": stations}
            lines.append(entry)
        if city == "bj":
            # 13/18改造拆分远期 (user 2026-12-20 image):
            # 13马连洼—东直门 / 18车公庄—天通苑东, station
            # order reuses existing operating stations only.
            for nm, seg, sts in EXTRA_BJ:
                lines.append({"line": nm, "segment": seg,
                              "stations": estimate(
                                  [[s, None, None] for s in sts],
                                  latlng_table(city), city)})
        packed = {"city": city, "lines": lines}
        out_path = os.path.join(
            OUT, "construction-%s.json" % city)
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(packed, f, ensure_ascii=False,
                      separators=(",", ":"))
            f.write("\n")
        segs = sum(drawable(l["stations"]) for l in lines)
        total += segs
        est = sum(1 for l in lines for st in l["stations"]
                  if len(st) > 3)
        print("%s lines=%d drawable-segments=%d "
              "estimated-stations=%d bytes=%d"
              % (city, len(lines), segs, est,
                 os.path.getsize(out_path)))
    print("TOTAL drawable-segments=%d" % total)


if __name__ == "__main__":
    main()
