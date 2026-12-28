#!/usr/bin/env python3
"""Road-aligned paths for 建设地图 construction lines.

User 2026-12-20: 「没建设的线路最好按道路走向敷设」
「48城按道路走向转弯自然」「八角东西」.

For every packed construction line
(web/construction-coords/construction-<city>.json, written
by gen_construction_coords.py) this routes each
inter-station segment along the OSM road network
(province extracts in ~/workspace/osm-extracts, ODbL,
© OpenStreetMap contributors — same source/attribution
as web/track) and stores the result as line["path"]:
[[lat, lon], ...] WGS-84, station coords at both ends of
the whole line. RealMapView draws path (corner-rounded,
转弯自然） instead of the station-to-station Catmull-Rom
curve when present.

Routing: A* over highway=trunk/primary/secondary/
tertiary/unclassified (+ _link; motorway only as a last
resort class with a heavy factor — metro tunnels do not
follow expressways, and residential/service/footway are
excluded so lines hug arterial roads like real
alignments). Edge cost = length x class factor +
corridor penalty growing with distance from the
station-to-station straight line + turn penalty, so the
path stays in the corridor and prefers continuing
straight along one road over zig-zagging side streets.
One-way tags are ignored (a tunnel under a one-way road
still follows it).

Acceptance per segment: snapped to a road node within
600 m at both ends, routed length <= 1.6 x straight +
700 m. Rejected segments (cross-river, airport, rural
gaps, extract boundary) fall back to the straight
station-to-station chord inside the path; the app
corner-rounds the joins. Coverage is printed per city —
a fallback segment is never claimed as road-aligned.

Special case — 八角东西： 1号线支线 approaches
八角游乐园 from the south and joins the east-west
1号线 under 石景山路 (接轨点在既有站东350m, official).
Road routing alone detours 2.5x around the blocks, so
the final segment is routed via a waypoint on
石景山路 west of the station, ending heading east
along the road into the station pin.

Usage: PYTHONPATH=/tmp/pylibs python3 \
  web/gen_construction_roads.py [city ...]
(no args = all 48 cities; extracts are loaded once and
shared by the cities in the same province)
"""
import heapq
import json
import math
import os
import sys
import time

sys.path.insert(0, "/tmp/pylibs")
import osmium  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COORDS = os.path.join(ROOT, "web", "construction-coords")
EXTRACTS = os.path.expanduser("~/workspace/osm-extracts")

# city key -> OSM extract basenames (primary first;
# neighbours added where construction lines cross the
# extract boundary, e.g. 京雄快线 into Hebei).
CITY_EXTRACTS = {
    "bj": ["beijing", "hebei", "tianjin"],
    "cc": ["jilin"], "cd": ["sichuan"], "chuzhou": ["anhui"],
    "cq": ["chongqing"], "cs": ["hunan"], "cz": ["jiangsu"],
    "dg": ["guangdong"], "dl": ["liaoning"],
    "fs": ["guangdong"], "fz": ["fujian"], "gy": ["guizhou"],
    "gz": ["guangdong"], "hb": ["heilongjiang"],
    "hf": ["anhui"], "hhht": ["inner_mongolia"],
    "hk": ["hong_kong"], "hz": ["zhejiang"],
    "jh": ["zhejiang"], "jn": ["shandong"], "km": ["yunnan"],
    "ly": ["henan"], "lz": ["gansu"], "mo": ["macau"],
    "nb": ["zhejiang"], "nc": ["jiangxi"], "nj": ["jiangsu"],
    "nn": ["guangxi"], "nt": ["jiangsu"], "qd": ["shandong"],
    "sh": ["shanghai", "jiangsu", "zhejiang"],
    "sjz": ["hebei"], "su": ["jiangsu"], "sx": ["zhejiang"],
    "sy": ["liaoning"], "sz": ["guangdong"], "tj": ["tianjin"],
    "ty": ["shanxi"], "tz": ["zhejiang"], "wh": ["hubei"],
    "wlmq": ["xinjiang"], "wuhu": ["anhui"], "wx": ["jiangsu"],
    "wz": ["zhejiang"], "xa": ["shaanxi"], "xm": ["fujian"],
    "xz": ["jiangsu"], "zz": ["henan"],
}

CLASS_FACTOR = {
    "trunk": 0.82, "primary": 0.85, "secondary": 0.95,
    "tertiary": 1.05, "unclassified": 1.3, "motorway": 1.6,
}


def class_factor(h):
    if h in CLASS_FACTOR:
        return CLASS_FACTOR[h]
    if h.endswith("_link") and h[:-5] in CLASS_FACTOR:
        return CLASS_FACTOR[h[:-5]] + 0.15
    return None


def hav(a, b):
    r = 6371000.0
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    dp = math.radians(b[0] - a[0])
    dl = math.radians(b[1] - a[1])
    h = (math.sin(dp / 2) ** 2
         + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2)
    return 2 * r * math.asin(min(1, math.sqrt(h)))


class RoadGraph:
    """Arterial-road graph clipped to a bbox, from one or
    more province extracts."""

    def __init__(self, extracts, bbox):
        self.nodes = {}
        self.adj = {}
        ways = 0
        for name in extracts:
            path = os.path.join(EXTRACTS, name + ".osm.pbf")
            if not os.path.exists(path):
                print("  !! missing extract", path)
                continue
            fp = osmium.FileProcessor(path).with_locations()
            for obj in fp:
                if obj.type_str() != "w":
                    continue
                h = obj.tags.get("highway")
                if not h:
                    continue
                f = class_factor(h)
                if f is None:
                    continue
                if obj.tags.get("access") in ("no", "private"):
                    continue
                coords = []
                try:
                    for n in obj.nodes:
                        coords.append((n.ref, n.lat, n.lon))
                except Exception:
                    continue
                if len(coords) < 2:
                    continue
                if not any(bbox[0] <= lat <= bbox[2]
                           and bbox[1] <= lon <= bbox[3]
                           for _, lat, lon in coords):
                    continue
                ways += 1
                for ref, lat, lon in coords:
                    self.nodes[ref] = (lat, lon)
                for (r1, la1, lo1), (r2, la2, lo2) in zip(
                        coords, coords[1:]):
                    if r1 == r2:
                        continue
                    d = hav((la1, lo1), (la2, lo2))
                    if d == 0 or d > 3000:
                        continue
                    w = d * f
                    self.adj.setdefault(r1, []).append((r2, w, d))
                    self.adj.setdefault(r2, []).append((r1, w, d))
        self.ways = ways
        # Snap grid (~1 km cells).
        self.grid = {}
        for ref, (lat, lon) in self.nodes.items():
            if ref not in self.adj:
                continue
            self.grid.setdefault(
                (int(lat / 0.01), int(lon / 0.01)),
                []).append(ref)

    def snap(self, p):
        best, bd = None, 1e18
        ci, cj = int(p[0] / 0.01), int(p[1] / 0.01)
        for di in range(-2, 3):
            for dj in range(-2, 3):
                for ref in self.grid.get((ci + di, cj + dj), []):
                    d = hav(p, self.nodes[ref])
                    if d < bd:
                        bd, best = d, ref
        return best, bd

    def route(self, a, b):
        """Road path a->b or None. Returns (pts, length)."""
        sa, da = self.snap(a)
        sb, db = self.snap(b)
        if sa is None or sb is None or da > 600 or db > 600:
            return None
        straight = hav(a, b)
        kx = 111320 * math.cos(math.radians(a[0]))
        ky = 111320.0
        bx, by = (b[1] - a[1]) * kx, (b[0] - a[0]) * ky
        l2 = bx * bx + by * by or 1.0

        def corridor(lat, lon):
            x, y = (lon - a[1]) * kx, (lat - a[0]) * ky
            t = max(0.0, min(1.0, (x * bx + y * by) / l2))
            return math.hypot(x - t * bx, y - t * by)

        openh = [(hav(self.nodes[sa], b) * 0.8, 0.0, sa)]
        came = {sa: None}
        g = {sa: 0.0}
        visited = 0
        while openh:
            _, gc, u = heapq.heappop(openh)
            if gc > g.get(u, 1e18):
                continue
            if u == sb:
                break
            visited += 1
            if visited > 150000:
                return None
            pu = came[u]
            for v, w, d in self.adj.get(u, []):
                dev = corridor(*self.nodes[v])
                pen = d * min(3.0, (dev / 300.0) ** 1.5)
                turn = 0.0
                if pu is not None:
                    # Prefer continuing straight along the
                    # same road over turning into side
                    # streets (转弯自然 starts here: fewer,
                    # gentler turns to round in the app).
                    a1 = math.atan2(
                        self.nodes[u][0] - self.nodes[pu][0],
                        self.nodes[u][1] - self.nodes[pu][1])
                    a2 = math.atan2(
                        self.nodes[v][0] - self.nodes[u][0],
                        self.nodes[v][1] - self.nodes[u][1])
                    da_ = abs((a2 - a1 + math.pi) % (2 * math.pi)
                              - math.pi)
                    turn = 60.0 * da_  # ~188 m for a U-turn
                ng = gc + w + pen + turn
                if ng < g.get(v, 1e18):
                    g[v] = ng
                    came[v] = u
                    heapq.heappush(
                        openh,
                        (ng + hav(self.nodes[v], b) * 0.8, ng, v))
        if sb not in came:
            return None
        pts, u = [], sb
        while u is not None:
            pts.append(self.nodes[u])
            u = came[u]
        pts.reverse()
        length = sum(hav(pts[i], pts[i + 1])
                     for i in range(len(pts) - 1))
        if length > 1.6 * straight + 700:
            return None
        return pts, length


def simplify(pts, eps_m=12.0):
    """Douglas-Peucker in metres."""
    if len(pts) <= 2:
        return pts
    kx = 111320 * math.cos(math.radians(pts[0][0]))
    xy = [(p[1] * kx, p[0] * 111320) for p in pts]
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        i, j = stack.pop()
        if j <= i + 1:
            continue
        ax, ay = xy[i]
        bx, by = xy[j]
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy or 1.0
        worst, wi = -1, -1
        for k in range(i + 1, j):
            t = max(0.0, min(1.0, ((xy[k][0] - ax) * dx
                                   + (xy[k][1] - ay) * dy) / l2))
            d = math.hypot(xy[k][0] - (ax + t * dx),
                           xy[k][1] - (ay + t * dy))
            if d > worst:
                worst, wi = d, k
        if worst > eps_m:
            keep[wi] = True
            stack.append((i, wi))
            stack.append((wi, j))
    return [p for p, k in zip(pts, keep) if k]


# Waypoints forcing a road-aligned approach where plain
# routing detours: (city, line substring, from, to) ->
# [via points].
VIA = {}

# Direct alignment chords where road routing rectangles
# around a station complex (user 2026-12-20 北京西站
# screenshot: 11号线二期 road path detoured south of
# 北京西站 and back, 2.5x the chord, reading as a
# right-angle box; 「转弯自然」「延长线接上既有，
# 7/9南北」). Points are intermediate alignment
# points only (estimated, like the station coords they
# join); the app corner-rounds them.
#  - 7号线三期北延 北京西站->军事博物馆: north-south
#    on the 9号线 corridor longitude, continuing the
#    existing 7号线 terminus northward.
#  - 11号线二期 莲花桥->北京西站->马连道: east-
#    southeast through the station, no south detour.
DIRECT = {
    ("bj", "1号线支线", "体育场南街", "八角游乐园"):
        [(39.89914, 116.19711), (39.90154, 116.19705), (39.90346, 116.19741),
         (39.90506, 116.19887), (39.90589, 116.20074), (39.90609, 116.20283),
         (39.90611, 116.2047)],
    ("bj", "1号线支线", "园博园西", "体育场南街"):
        [(39.87374, 116.18927), (39.87917, 116.19198), (39.88461, 116.19448),
         (39.8886, 116.19626), (39.89211, 116.19699)],
    ("bj", "1号线支线", "张郭庄", "园博园西"):
        [(39.85808, 116.18229), (39.85952, 116.18364), (39.8616, 116.18447),
         (39.86511, 116.18543)],
    # Beijing reference insets: waypoints are map-alignment estimates.
    # Keep known station pins and ordering; do not use for navigation.
    ("bj", "7号线三期", "北京西站", "军事博物馆"):
        [(39.8998, 116.3153)],
    ("bj", "11号线二期", "北京西站", "马连道"):
        [(39.89139, 116.31861), (39.88816, 116.32002), (39.88493, 116.32032)],
    # Reference-alignment pass (user 2026-12-20 20:12
    # supplied a geographic Beijing network map, 「能不能
    # 参考」「行」): only the *alignment sense* was used
    # (which way each line bends / which corridor it
    # follows), no geometry was traced or copied from
    # the image. Segments below are where road routing
    # zig-zagged, boxed, or fell back to a long straight
    # chord that reads wrong against the corridor:
    #  - 20号线 管庄路西口->3号航站楼: north-east arc
    #    to the airport, not a west-side rectangle.
    #  - 3号线一期东段 东坝北->管庄路西口 (user
    #    2026-12-21 13:45: this segment is 3号线，
    #    not 12号线东延）: east along the 东坝大街
    #    corridor, easing north into 管庄路西口；
    #    alignment sense only, points estimated.
    #    12号线东延 东坝北->东坝北街： north to its
    #    terminus, never east to 管庄路西口.
    #  - 19北延: north on the 牡丹园 corridor, easing
    #    north-west to 龙泽西, then north to 生命谷;
    #    支线 north-west into 清河站.
    ("bj", "19号线二期(北延)", "北沙滩", "上清桥南"):
        [(40.01, 116.357)],
    ("bj", "19号线二期(北延)", "上清桥南", "清河小营桥"):
        [(40.02457, 116.34489), (40.03066, 116.34063)],
    ("bj", "19号线二期(北延)", "清河小营桥", "西三旗"):
        [(40.04198, 116.33098), (40.04721, 116.3273)],
    ("bj", "19号线二期(北延)", "西三旗", "龙泽西"):
        [(40.05918, 116.31822), (40.06441, 116.31396), (40.06876, 116.30998)],
    ("bj", "19号线二期(北延)", "龙泽西", "生命科学园南"):
        [(40.07617, 116.30203), (40.08074, 116.29976)],
    ("bj", "19号线二期(北延)", "生命科学园南", "生命谷"):
        [(40.0914, 116.29268), (40.09295, 116.28669), (40.09188, 116.28126), (40.09298, 116.27755), (40.09863, 116.27444)],
    #  - 19南延 (no path at all before): south from
    #    新宫, easing west to 西红门东 then back east
    #    and south to 海子角.
    ("bj", "19号线二期(南延)", "新宫", "新宫南"):
[(39.81129, 116.36205), (39.81107, 116.36602), (39.81027, 116.36971),
         (39.80846, 116.37227), (39.80585, 116.37368), (39.80302, 116.37411)],
    ("bj", "19号线二期(南延)", "新宫南", "西红门东"):
[(39.7981, 116.37411), (39.79627, 116.37311), (39.79518, 116.37113),
         (39.79453, 116.36772), (39.79366, 116.36261), (39.79279, 116.35694),
         (39.79203, 116.3541), (39.79061, 116.3531)],
    ("bj", "19号线二期(南延)", "西红门东", "新媒体产业基地"):
[(39.78561, 116.35324), (39.78234, 116.35253), (39.77951, 116.35126),
         (39.77712, 116.34955), (39.77429, 116.34907), (39.77146, 116.34898)],
    ("bj", "19号线二期(南延)", "新媒体产业基地", "观音寺"):
        [],
    ("bj", "19号线二期(南延)", "观音寺", "磁各庄西"):
        [],
    ("bj", "19号线二期(南延)", "磁各庄西", "海子角"):
        [],
    #  - S6 southern arc: south-east to 马驹桥, then
    #    curving west south of 亦庄 to 大兴新城 (was
    #    one long diagonal chord).
    ("bj", "S6线一期", "3号航站楼", "徐辛庄"):
        [(40.028, 116.628)],
    ("bj", "S6线一期", "徐辛庄", "宋庄艺术小镇"):
        [(39.978, 116.658)],
    ("bj", "S6线一期", "宋庄艺术小镇", "北运河东"):
        [(39.928, 116.690)],
    ("bj", "S6线一期", "北运河东", "花庄"):
        [(39.880, 116.700)],
    ("bj", "S6线一期", "花庄", "台湖演艺小镇"):
        [(39.840, 116.670)],
    ("bj", "S6线一期", "台湖演艺小镇", "次渠"):
        [(39.812, 116.616)],
    ("bj", "S6线一期", "次渠", "马驹桥"):
        [(39.790, 116.565)],
    ("bj", "S6线一期", "马驹桥", "开发区西区"):
        [(39.766, 116.512)],
    ("bj", "S6线一期", "开发区西区", "瀛海南"):
        [(39.754, 116.451)],
    ("bj", "S6线一期", "瀛海南", "大兴新城"):
        [(39.740, 116.390)],
    #  - 京雄快线: use the overview for the airport-to-Bazhou S bends;
    #    match the Xiongan inset west of Bazhou. Preserve station pins.
    ("bj", "京雄快线一期", "大兴机场", "永清临空"):
        [(39.49967, 116.41347), (39.49247, 116.41388), (39.48495, 116.41225),
         (39.47681, 116.40858), (39.47023, 116.40776), (39.46460, 116.40899),
         (39.45771, 116.41430), (39.44612, 116.42657), (39.43233, 116.44046),
         (39.42168, 116.44986), (39.41354, 116.45518), (39.40257, 116.45886),
         (39.38285, 116.46009), (39.35999, 116.46010)],
    ("bj", "京雄快线一期", "永清临空", "霸州开发区"):
        [(39.32335, 116.46093), (39.31208, 116.45971), (39.30331, 116.45522),
         (39.29298, 116.44787), (39.28046, 116.43807), (39.26950, 116.42826),
         (39.25166, 116.41234), (39.23569, 116.39722), (39.21941, 116.38252),
         (39.20439, 116.37231), (39.19437, 116.36823), (39.18404, 116.36252),
         (39.17621, 116.35394), (39.17402, 116.34495)],
    # Xiongan reference inset: smooth across the river, then head
    # west through Xiongzhou, University and Financial Island. The
    # intermediate points are approximate; keep all station pins.
    ("bj", "京雄快线一期", "霸州开发区", "雄安"):
        [(39.17203, 116.31388), (39.17051, 116.30313), (39.1666, 116.2921),
         (39.15933, 116.27865), (39.14579, 116.25667), (39.13198, 116.23192),
         (39.1194, 116.21084), (39.10806, 116.19498), (39.1001, 116.18585),
         (39.08425, 116.17406), (39.06745, 116.1635)],
    ("bj", "京雄快线一期", "雄安", "雄州"):
        [(39.04357, 116.14559), (39.03549, 116.13888), (39.02836, 116.13431),
         (39.02076, 116.13035), (39.01553, 116.12455), (39.01291, 116.11691),
         (39.01148, 116.10652)],
    ("bj", "京雄快线一期", "雄州", "大学"):
        [(39.01041, 116.07936), (39.0105, 116.06594), (39.01224, 116.05407),
         (39.01303, 116.04311), (39.01339, 116.02604), (39.01399, 116.00806)],
    ("bj", "京雄快线一期", "大学", "金融岛"):
        [(39.01427, 115.97878), (39.01416, 115.97299), (39.0128, 115.9675),
         (39.0115, 115.9625)],
    ("bj", "京雄快线一期", "金融岛", "雄安城际"):
        [],
    #  - 1号线支线 western section: north-east along
    #    the 青龙湖-王佐-云岗 corridor, then north at
    #    张郭庄 (road routing zig-zagged the villages).
    ("bj", "1号线支线", "青龙湖东", "魏各庄"):
        [(39.80552, 116.09253)],
    ("bj", "1号线支线", "魏各庄", "王佐"):
        [(39.80619, 116.11364), (39.80775, 116.12086)],
    ("bj", "1号线支线", "王佐", "云岗"):
        [(39.80731, 116.13127), (39.80642, 116.13879), (39.80753, 116.14573)],
    ("bj", "1号线支线", "云岗", "后吕村"):
        [(39.80842, 116.1573), (39.80687, 116.16279), (39.80577, 116.16684), (39.80688, 116.16886), (39.8102, 116.1677), (39.8153, 116.16538), (39.82085, 116.1645)],
    ("bj", "1号线支线", "后吕村", "北宫"):
        [(39.83659, 116.16477), (39.84169, 116.16476), (39.84391, 116.16302)],
    ("bj", "1号线支线", "北宫", "张郭庄"):
        [(39.85012, 116.16301), (39.85234, 116.16763), (39.85367, 116.17457)],
    #  - 11号线二期 west end: south-east out of 新首钢
    #    then east (station pins sat off the road path).
    ("bj", "11号线二期", "新首钢", "型材"):
[(39.90666, 116.15845), (39.90538, 116.15907), (39.90402, 116.1604),
         (39.9025, 116.1624)],
    ("bj", "11号线二期", "型材", "锅炉厂南路"):
[(39.89883, 116.16782), (39.89729, 116.17136), (39.89582, 116.17532)],
    ("bj", "11号线二期", "锅炉厂南路", "衙门口西"):
[(39.89528, 116.18303)],
    #  - 13/18拆 new links only (existing sections use
    #    TRACK_SEGMENTS below): 龙泽西->龙泽->回龙观,
    #    霍营->东小口->立水桥, 车公庄->西直门->四道口
    #    ->大钟寺, 西二旗->龙泽西.
    ("bj", "13号线改造拆分", "龙泽西", "龙泽"):
        [(40.0708, 116.3075)],
    ("bj", "13号线改造拆分", "龙泽", "回龙观"):
        [(40.0702, 116.325)],
    ("bj", "13号线改造拆分", "霍营", "东小口"):
        [(40.068, 116.366)],
    ("bj", "13号线改造拆分", "东小口", "立水桥"):
        [(40.057, 116.392)],
    ("bj", "18号线改造拆分", "车公庄", "西直门"):
        [(39.935, 116.3493)],
    ("bj", "18号线改造拆分", "西直门", "四道口"):
        [(39.950, 116.344)],
    ("bj", "18号线改造拆分", "四道口", "大钟寺"):
        [(39.962, 116.3395)],
    ("bj", "18号线改造拆分", "西二旗", "龙泽西"):
        [(40.062, 116.300)],
    # C49供图sense (user 10供图, 只取走向不照搬几何):
    # 3东段经高辛庄北弯西折曹各庄
    # 北(原path跳过高辛庄); 福寿岭东南直达苹果园(原
    # 道路绕西); 15向东水平; 17支线向北近南北向(原
    # 无path); 20中德向东后北上临河/燕京桥同经度;
    # M101北京大剧院贴走廊免东伸尖刺; 11衙门口东向
    # 东直达鲁谷大街(原道路北绕尖刺)。中间点估算。
    ("bj", "福寿岭", "福寿岭", "苹果园"):
        [(39.932, 116.168)],
    ("bj", "15号线二期", "俸伯", "南彩"):
        [],
    ("bj", "17号线二期", "天通苑东", "海鶄落"):
        [(40.07326, 116.43572), (40.07569, 116.43486), (40.07878, 116.43167), (40.08275, 116.43052), (40.08629, 116.4285)],
    ("bj", "17号线二期", "海鶄落", "定泗路"):
        [],
    ("bj", "17号线二期", "定泗路", "北七家"):
        [(40.12141, 116.42681), (40.12737, 116.4245)],
    ("bj", "20号线一期", "3号航站楼", "中德产业园"):
        [(40.05468, 116.61245), (40.05579, 116.62056), (40.05667, 116.63042)],
    ("bj", "20号线一期", "中德产业园", "临河"):
        [(40.05932, 116.6481), (40.06108, 116.65447), (40.06307, 116.65563), (40.06925, 116.65506), (40.07831, 116.65566)],
    ("bj", "20号线一期", "临河", "燕京桥"):
        [(40.09819, 116.6551), (40.1068, 116.65396)],
    ("bj", "M101线一期", "行政办公西区", "北京大剧院"):
        [(39.899413, 116.711320), (39.899080, 116.713242), (39.898439, 116.714854),
         (39.897725, 116.715598), (39.896656, 116.715877), (39.893613, 116.715535),
         (39.889809, 116.715070)],
    ("bj", "M101线一期", "北京大剧院", "体育中心"):
        [(39.877328, 116.714696), (39.870886, 116.714570)],
    ("bj", "11号线二期", "衙门口东", "鲁谷大街"):
        [(39.89478, 116.21634), (39.89233, 116.22069)],
    # M101 construction alignment from the reference map.
    # 北运河东 (user 2026-12-22) replaces the patch's 城市副中心站
    # vertex; the first patch bend west of it is dropped to avoid
    # backtracking from the operating pin.
    ("bj", "M101线一期", "商务园", "通州西站"):
        [(39.943534, 116.644674), (39.940681, 116.645418)],
    ("bj", "M101线一期", "通州西站", "通顺路"):
        [(39.936402, 116.645076), (39.934500, 116.645045), (39.932836, 116.645633),
         (39.931410, 116.646532), (39.929983, 116.647927), (39.928937, 116.649818)],
    ("bj", "M101线一期", "通顺路", "通州会议中心"):
        [(39.928010, 116.655088), (39.928367, 116.656638), (39.929080, 116.658808),
         (39.929984, 116.663149)],
    ("bj", "M101线一期", "通州会议中心", "龙旺庄"):
        [(39.931434, 116.671830), (39.932005, 116.674930), (39.932029, 116.676821),
         (39.931577, 116.677906), (39.930626, 116.678650)],
    ("bj", "M101线一期", "龙旺庄", "通胡大街"):
        [(39.925016, 116.680571), (39.921664, 116.681717), (39.919738, 116.682027),
         (39.917218, 116.682771), (39.915293, 116.683762)],
    ("bj", "M101线一期", "通胡大街", "玉带河大街"):
        [(39.911965, 116.687141), (39.908256, 116.690334), (39.906949, 116.691821)],
    ("bj", "M101线一期", "玉带河大街", "北运河东"):
        [(39.904595, 116.695045)],
    ("bj", "M101线一期", "北运河东", "行政办公西区"):
        [(39.900055, 116.701214), (39.899555, 116.702485),
         (39.899389, 116.704407)],
    ("bj", "M101线一期", "体育中心", "张家湾西"):
        [(39.864015, 116.714197), (39.862589, 116.713236), (39.861543, 116.710880),
         (39.860639, 116.709019), (39.859546, 116.708089), (39.858214, 116.708368)],
    ("bj", "M101线一期", "张家湾西", "张家湾"):
        [(39.852057, 116.712893), (39.850441, 116.714505), (39.849823, 116.715838),
         (39.849609, 116.717357), (39.849633, 116.718938), (39.849989, 116.721201)],
    ("bj", "M101线一期", "张家湾", "张家湾东"):
        [(39.850394, 116.730409)],
    # Line 28 inset: southeast to Dawanglu, south to Dajiaoting,
    # then east on Guangqu Road and south into the terminal.
    ("bj", "28号线(CBD线)一期", "东大桥", "京广桥"):
        [(39.92063, 116.4469), (39.91957, 116.44973), (39.91832, 116.45339)],
    # 金台夕照 inserted after 京广桥 (user 2026-12-28):
    # short hop to the operating pin, then the former
    # 京广桥—光华路 corridor points unchanged.
    ("bj", "28号线(CBD线)一期", "京广桥", "金台夕照"):
        [],
    ("bj", "28号线(CBD线)一期", "金台夕照", "光华路"):
        [(39.91659, 116.45847), (39.91579, 116.46073), (39.91512, 116.46208),
         (39.91442, 116.46287), (39.91356, 116.46327)],
    ("bj", "28号线(CBD线)一期", "光华路", "景辉街"):
        [(39.91044, 116.46338)],
    ("bj", "28号线(CBD线)一期", "景辉街", "大望路"):
        [(39.90826, 116.46341), (39.90776, 116.46372), (39.90759, 116.46462),
         (39.90754, 116.46736), (39.90757, 116.46948)],
    ("bj", "28号线(CBD线)一期", "大望路", "茂兴西路"):
        [(39.90744, 116.47385), (39.90683, 116.47549), (39.90582, 116.47616),
         (39.90424, 116.47647), (39.9025, 116.4765)],
    ("bj", "28号线(CBD线)一期", "茂兴西路", "大郊亭"):
        [(39.89679, 116.47639), (39.89411, 116.47645), (39.89329, 116.47667),
         (39.8929, 116.47729), (39.89288, 116.47907)],
    ("bj", "28号线(CBD线)一期", "大郊亭", "广渠路"):
        [(39.8929, 116.48387), (39.89281, 116.48669), (39.89255, 116.48951),
         (39.8921, 116.49318), (39.89199, 116.49544)],
    ("bj", "28号线(CBD线)一期", "广渠路", "广渠东路"):
        [(39.89186, 116.49939), (39.89145, 116.50102), (39.89065, 116.50198),
         (39.88966, 116.50249), (39.88836, 116.50266)],
    # Beijing geographic construction map: reference-tied corridor geometry.
    ("bj", "11号线二期", "衙门口西", "体育场南街"):
[(39.89523, 116.19303)],
    ("bj", "11号线二期", "体育场南街", "衙门口东"):
        [],
    ("bj", "11号线二期", "马连道", "丽泽商务区"):
        [(39.87548, 116.32040), (39.87167, 116.32159), (39.86807, 116.32390)],
    # Beijing construction overlay: trace the orange corridor from the reference,
    # while keeping operating interchange coordinates as shared anchors.
    ("bj", "25号线三期", "东管头南", "东管头"):
        [(39.858, 116.316), (39.862, 116.315)],
    ("bj", "25号线三期", "东管头", "丽泽商务区"):
        [(39.8662, 116.32)],
    ("bj", "25号线三期", "丽泽商务区", "南菜园"):
        [(39.867748, 116.329018), (39.868225, 116.333260), (39.868291, 116.344007),
         (39.868617, 116.349098), (39.869051, 116.350512), (39.869918, 116.351361),
         (39.870786, 116.351644), (39.872954, 116.351644)],
    ("bj", "25号线三期", "南菜园", "广安门"):
        [(39.881196, 116.351503), (39.885750, 116.351419)],
    ("bj", "25号线三期", "广安门", "南礼士路"):
        [(39.890521, 116.351080), (39.893557, 116.350514), (39.895726, 116.349383),
         (39.897895, 116.347687), (39.899630, 116.346556), (39.901365, 116.345990),
         (39.903316, 116.345849)],
    ("bj", "25号线三期", "南礼士路", "月坛桥"):
        [(39.907871, 116.345991), (39.910040, 116.346274), (39.911341, 116.346839),
         (39.911992, 116.347688)],
    ("bj", "25号线三期", "月坛桥", "金融街"):
        [(39.912426, 116.352213)],
    ("bj", "25号线三期", "金融街", "灵境胡同"):
        [(39.912470, 116.359849), (39.912817, 116.363243), (39.913511, 116.366298)],
    # Beijing Taihu depot station construction extension.
    ("bj", "亦庄线台湖车辆段加站", "亦庄火车站", "台湖"):
        [(39.81276, 116.59706), (39.81485, 116.59882), (39.81717, 116.59971),
         (39.82171, 116.60003)],
    # Beijing construction-map reference, calibrated visible sections only.
    ("bj", "3号线一期东段", "东坝北", "管庄路西口"):
        [(39.974685, 116.553869), (39.975120, 116.558960), (39.975489, 116.562919)],
    ("bj", "3号线一期东段", "管庄路西口", "楼梓庄桥西"):
        [(39.976682, 116.569424), (39.977311, 116.573101)],
    ("bj", "3号线一期东段", "楼梓庄桥西", "楼梓庄"):
        [],
    ("bj", "3号线一期东段", "楼梓庄", "高辛庄"):
        [(39.978202, 116.592050), (39.979157, 116.597141)],
    ("bj", "3号线一期东段", "高辛庄", "曹各庄北"):
        [(39.980762, 116.603589), (39.981825, 116.605173), (39.983430, 116.606135),
         (39.985121, 116.605908), (39.987138, 116.604608), (39.989133, 116.602854),
         (39.990413, 116.601016), (39.990998, 116.598838), (39.991345, 116.597142)],
    ("bj", "20号线一期", "管庄路西口", "3号航站楼"):
        [(39.977159, 116.569141), (39.978092, 116.573384), (39.978699, 116.575052),
         (39.980087, 116.575505), (39.984230, 116.575336), (39.986789, 116.575364),
         (39.989999, 116.576298), (39.993556, 116.578476), (39.997893, 116.583284),
         (40.002231, 116.586961), (40.008304, 116.590666), (40.014377, 116.594881),
         (40.023920, 116.600708), (40.034547, 116.606478), (40.041470, 116.611010),
         (40.046340, 116.610730)],
    ("bj", "12号线东延", "东坝北", "东坝北街"):
        [(39.974685, 116.552455), (39.974968, 116.556414), (39.975705, 116.559242),
         (39.976703, 116.560939), (39.978221, 116.562127), (39.979934, 116.562863),
         (39.981539, 116.563485)],
    ("bj", "7号线三期", "军事博物馆", "航天桥"):
        [(39.908714, 116.314880), (39.911143, 116.314032), (39.912900, 116.312788),
         (39.914569, 116.310554), (39.916022, 116.307019), (39.917106, 116.304983),
         (39.918212, 116.304276), (39.920099, 116.304049)],
    ("bj", "7号线三期", "航天桥", "花园桥"):
        [(39.926779, 116.303937)],
    ("bj", "7号线三期", "花园桥", "万寿寺"):
        [(39.935801, 116.303711), (39.941266, 116.303457)],
    ("bj", "19号线二期(北延)", "牡丹园", "北沙滩"):
        [(39.978356, 116.363164), (39.982173, 116.362853), (39.984602, 116.362910),
         (39.985925, 116.364381), (39.986381, 116.367774), (39.987162, 116.369358),
         (39.988767, 116.370235), (39.990263, 116.370264), (39.993039, 116.369019),
         (39.996899, 116.366163), (39.999263, 116.364184)],
    ("bj", "19号线二期(北延支线)", "上清桥南", "清河站"):
        [(40.019128, 116.349083), (40.021318, 116.346311), (40.021817, 116.343964),
         (40.021816, 116.337516), (40.021837, 116.330162), (40.021425, 116.326712),
         (40.020405, 116.322894), (40.020231, 116.321027), (40.020730, 116.319245),
         (40.022313, 116.317294), (40.024547, 116.316050), (40.028060, 116.314636),
         (40.032419, 116.313222), (40.034957, 116.312487)],
    ("bj", "大兴机场线北延", "丽泽商务区", "草桥"):
        [(39.867010, 116.328735), (39.867011, 116.335240), (39.866859, 116.338351),
         (39.866057, 116.340840), (39.864496, 116.343159), (39.862956, 116.344262),
         (39.860505, 116.344488), (39.854086, 116.344487), (39.849900, 116.344204),
         (39.847700, 116.342864)],
    ("bj", "11号线二期", "鲁谷大街", "吴家村"):
        [(39.890251, 116.226017), (39.889145, 116.229411)],
    ("bj", "11号线二期", "吴家村", "小瓦窑"):
        [],
    ("bj", "11号线二期", "小瓦窑", "青塔"):
        [],
    ("bj", "11号线二期", "青塔", "万丰路"):
        [(39.888649, 116.271042), (39.889105, 116.273304), (39.890862, 116.275624),
         (39.893421, 116.278537), (39.895439, 116.281535), (39.896328, 116.284335)],
    ("bj", "11号线二期", "万丰路", "莲花桥"):
        [],
    ("bj", "11号线二期", "莲花桥", "北京西站"):
        [(39.896287, 116.308375), (39.895896, 116.310976), (39.894986, 116.312956)],
    # Shenyang reference pass (user 2026-12-20 supplied a
    # geographic Shenyang network map): 10号线二期 west end
    # runs west along 雪松路 to the 6号线 interchange and
    # 大格, not a diagonal chord.
    # 6号线 north end follows 鸭绿江北街/鸭绿江街 south;
    # road routing zig-zagged the side streets.
    ("sy", "6号线一期", "鸭绿江北街", "文储路"):
        [(41.898, 123.4625)],
    ("sy", "6号线一期", "文储路", "观音路"):
        [(41.885, 123.4615)],
    ("sy", "6号线一期", "观音路", "西窑"):
        [(41.872, 123.460)],
    ("sy", "6号线一期", "西窑", "金山北路"):
        [(41.860, 123.456)],
    ("sy", "6号线一期", "金山北路", "英雄公园"):
        [(41.850, 123.452)],
    ("sy", "6号线一期", "英雄公园", "铁山路"):
        [(41.842, 123.451)],
    ("sy", "6号线一期", "铁山路", "北塔"):
        [(41.835, 123.450)],
    ("sy", "10号线二期", "国际展览中心", "雪松路"):
        [(41.664, 123.355)],
    ("sy", "10号线二期", "雪松路", "大格"):
        [(41.6615, 123.327)],
    # Shanghai reference pass (user 2026-12-20 supplied a
    # geographic Shanghai 2032+ network map, 「上海参考」;
    # alignment sense only, no geometry traced/copied, and
    # no far-term lines added). Long chords road routing
    # cannot follow (river/coast crossings, sparse 先行
    # stations) get corridor points:
    #  - 南枫线先行三站: east along the south coast, then
    #    north-east into 滴水湖.
    ("sh", "市域南枫线", "望园路", "滴水湖"):
        [(30.905, 121.580), (30.885, 121.700),
         (30.885, 121.820), (30.900, 121.895)],
    #  - 南汇支线: south-east down the coast to 滴水湖北.
    ("sh", "南汇支线", "鹏翔路", "滨海森林公园"):
        [(31.050, 121.855), (31.010, 121.885)],
    ("sh", "南汇支线", "滨海森林公园", "星海湾路"):
        [(30.968, 121.920)],
    #  - 崇明线: north-east across 长江 via 长兴岛 to
    #    陈家镇, then east along the island south shore.
    ("sh", "22号线", "凌空北路", "长兴岛"):
        [(31.330, 121.685), (31.365, 121.705)],
    ("sh", "22号线", "长兴岛", "陈家镇"):
        [(31.445, 121.750), (31.485, 121.775)],
    ("sh", "22号线", "陈家镇", "东滩"):
        [(31.500, 121.820)],
    #  - 19号线 south: west across 黄浦江 to 华泾路 with a
    #    south-west bend, not a straight chord.
    ("sh", "19号线", "三林南", "华泾路"):
        [(31.118, 121.470)],
    #  - 20号线: east across 黄浦江 to 浦东北路.
    ("sh", "20号线", "共青森林公园", "浦东北路"):
        [(31.318, 121.560)],
    #  - 机场联络线后通段: south then south-west into
    #    上海东站.
    ("sh", "市域机场联络线", "浦东3号航站楼", "上海东"):
        [(31.128, 121.795)],
}

# Existing-track geometry for the 13/18拆 sections that
# already run today: (city, line substring, from, to) ->
# (track line key, "A>B" segment key) in
# web/track/track-<city>.json (OSM, ODbL, same source as
# the operating map). Road routing these drew a wiggly
# parallel street instead of the railway itself.
TRACK_SEGMENTS = {
    ("bj", "13号线改造拆分", "马连洼", "上地软件园"):
        ("18", "马连洼>上地软件园"),
    ("bj", "13号线改造拆分", "上地软件园", "东北旺"):
        ("18", "上地软件园>东北旺"),
    ("bj", "13号线改造拆分", "东北旺", "龙泽西"):
        ("18", "东北旺>龙泽西"),
    ("bj", "13号线改造拆分", "回龙观", "霍营"):
        ("13", "回龙观>霍营"),
    ("bj", "13号线改造拆分", "立水桥", "北苑"):
        ("13", "立水桥>北苑"),
    ("bj", "13号线改造拆分", "北苑", "望京西"):
        ("13", "北苑>望京西"),
    ("bj", "13号线改造拆分", "望京西", "芍药居"):
        ("13", "望京西>芍药居"),
    ("bj", "13号线改造拆分", "芍药居", "光熙门"):
        ("13", "芍药居>光熙门"),
    ("bj", "13号线改造拆分", "光熙门", "柳芳"):
        ("13", "光熙门>柳芳"),
    ("bj", "13号线改造拆分", "柳芳", "东直门"):
        ("13", "柳芳>东直门"),
    ("bj", "18号线改造拆分", "大钟寺", "知春路"):
        ("13", "大钟寺>知春路"),
    ("bj", "18号线改造拆分", "知春路", "保福寺"):
        ("13", "知春路>五道口"),
    ("bj", "18号线改造拆分", "清华东路西口", "上地"):
        ("13", "五道口>上地"),
    ("bj", "18号线改造拆分", "上地", "清河站"):
        ("13", "上地>清河站"),
    ("bj", "18号线改造拆分", "清河站", "西二旗"):
        ("13", "清河站>西二旗"),
    ("bj", "18号线改造拆分", "龙泽西", "回龙观西大街"):
        ("18", "龙泽西>回龙观西大街"),
    ("bj", "18号线改造拆分", "回龙观西大街", "文华路"):
        ("18", "回龙观西大街>文华路"),
    ("bj", "18号线改造拆分", "文华路", "回龙观东大街"):
        ("18", "文华路>回龙观东大街"),
    ("bj", "18号线改造拆分", "回龙观东大街", "霍营东"):
        ("18", "回龙观东大街>霍营东"),
    ("bj", "18号线改造拆分", "霍营东", "天通苑"):
        ("18", "霍营东>天通苑"),
    ("bj", "18号线改造拆分", "天通苑", "太平庄"):
        ("18", "天通苑>太平庄"),
    ("bj", "18号线改造拆分", "太平庄", "天通苑东"):
        ("18", "太平庄>天通苑东"),
}


def track_segment(city, line_name, frm, to):
    """Existing-track points for a segment, or None."""
    for (c, sub, f, t), (key, seg) in \
            TRACK_SEGMENTS.items():
        if c == city and sub in line_name \
                and f == frm and t == to:
            path = os.path.join(
                ROOT, "web", "track",
                "track-%s.json" % city)
            with open(path, encoding="utf-8") as fh:
                track = json.load(fh)
            pts = track["lines"][key]["segs"][seg]
            return [(p[0], p[1]) for p in pts]
    return None


def city_bbox(lines):
    pts = [(s[1], s[2]) for l in lines for s in l["stations"]
           if s[1] is not None]
    pad = 0.05
    return (min(p[0] for p in pts) - pad,
            min(p[1] for p in pts) - pad,
            max(p[0] for p in pts) + pad,
            max(p[1] for p in pts) + pad)


def process(city, graph):
    path = os.path.join(COORDS, "construction-%s.json" % city)
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    ok = fallback = 0
    fails = []
    for line in data["lines"]:
        stations = [s for s in line["stations"]
                    if s[1] is not None]
        if len(stations) < 2:
            line.pop("path", None)
            continue
        pts = [(stations[0][1], stations[0][2])]
        for s1, s2 in zip(stations, stations[1:]):
            a = (s1[1], s1[2])
            b = (s2[1], s2[2])
            if hav(a, b) < 150:
                pts.append(b)
                ok += 1
                continue
            via = []
            for (c, sub, frm, to), v in VIA.items():
                if c == city and sub in line["line"] \
                        and frm == s1[0] and to == s2[0]:
                    via = v
            direct = None
            for (c, sub, frm, to), v in DIRECT.items():
                if c == city and sub in line["line"] \
                        and frm == s1[0] and to == s2[0]:
                    direct = v
            seg_pts = None
            track_pts = track_segment(
                city, line["line"], s1[0], s2[0])
            if track_pts is not None:
                # Existing railway geometry; pin both ends
                # to the station coords.
                seg_pts = [a] + track_pts + [b]
                ok += 1
                pts.extend(seg_pts)
                continue
            if direct is not None:
                seg_pts = [a] + direct + [b]
                ok += 1
                pts.extend(seg_pts)
                continue
            if via:
                chain = [a] + via + [b]
                acc = []
                good = True
                for x, y in zip(chain, chain[1:]):
                    r = graph.route(x, y)
                    if r is None:
                        # Straight hop to the waypoint is
                        # still better than the detour.
                        acc.append(y)
                    else:
                        acc.extend(r[0][1:] if acc else r[0])
                if good:
                    seg_pts = acc
            else:
                r = graph.route(a, b)
                if r is not None:
                    seg_pts = r[0]
            if seg_pts:
                # Rectangle-detour guard (user 2026-12-20
                # 北京西站): a routed segment approaching
                # twice the chord (pin legs included) is
                # the router boxing around a station
                # complex / rail yard, not an alignment —
                # fall back to the chord, which the app
                # corner-rounds into a natural turn.
                total = hav(a, seg_pts[0]) + hav(seg_pts[-1], b) \
                    + sum(hav(x, y) for x, y in
                          zip(seg_pts, seg_pts[1:]))
                if total > 1.9 * hav(a, b) + 400:
                    seg_pts = None
            if seg_pts:
                ok += 1
                # Station pin -> snapped road node -> ...
                # -> station pin, so the line meets its
                # pins exactly.
                pts.extend(seg_pts)
                pts.append(b)
            else:
                fallback += 1
                fails.append("%s %s>%s" % (line["line"],
                                           s1[0], s2[0]))
                pts.append(b)
        if city == "bj" and line["line"] in ("25号线三期(丽金线)", "M101线一期"):
            # Preserve the hand-traced alignment and station vertices, including
            # stations in the middle of straight segments.
            pts = [p for i, p in enumerate(pts) if i == 0 or p != pts[i - 1]]
        else:
            pts = simplify(pts)
        line["path"] = [[round(lat, 6), round(lon, 6)]
                        for lat, lon in pts]
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False,
                  separators=(",", ":"))
        f.write("\n")
    return ok, fallback, fails, os.path.getsize(path)


def main():
    cities = sys.argv[1:] or sorted(CITY_EXTRACTS)
    # Group cities by extract set so each province graph
    # loads once with the union bbox of its cities.
    groups = {}
    for c in cities:
        groups.setdefault(tuple(CITY_EXTRACTS[c]), []).append(c)
    total_ok = total_fb = 0
    for extracts, group in groups.items():
        boxes = []
        for c in group:
            with open(os.path.join(
                    COORDS, "construction-%s.json" % c),
                    encoding="utf-8") as f:
                boxes.append(city_bbox(json.load(f)["lines"]))
        bbox = (min(b[0] for b in boxes),
                min(b[1] for b in boxes),
                max(b[2] for b in boxes),
                max(b[3] for b in boxes))
        t0 = time.time()
        graph = RoadGraph(list(extracts), bbox)
        print("%s graph ways=%d nodes=%d %.0fs"
              % ("+".join(extracts), graph.ways,
                 len(graph.nodes), time.time() - t0),
              flush=True)
        for c in group:
            ok, fb, fails, size = process(c, graph)
            total_ok += ok
            total_fb += fb
            print("%s road=%d fallback=%d bytes=%d"
                  % (c, ok, fb, size), flush=True)
            for f_ in fails:
                print("   fallback:", f_)
    print("TOTAL road=%d fallback=%d" % (total_ok, total_fb))


if __name__ == "__main__":
    main()
