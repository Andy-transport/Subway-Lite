#!/usr/bin/env python3
"""Generate real track geometry (web/track/track-<city>.json) for the
real map (RealMapView) from OpenStreetMap route relations.

Cities: Beijing + Shanghai only (user 2026-12-13 「就编北京上海」).
Other cities keep the Catmull-Rom smoothing in RealMapView.

Source (legitimate public OSM extract, no Amap/Baidu data):
  https://download.openstreetmap.fr/extracts/asia/china/beijing.osm.pbf
  https://download.openstreetmap.fr/extracts/asia/china/shanghai.osm.pbf
  (province extracts by OpenStreetMap France, refreshed daily;
   2026-12-09 snapshot used for the committed files, md5-verified
   against the published .md5 sidecars.)
Data © OpenStreetMap contributors, ODbL 1.0
(https://www.openstreetmap.org/copyright). The app shows the
attribution on the map page and in the third-party list.

Method per app line (routes.json station order):
  1. Pick the OSM route relation (type=route, route=subway/
     light_rail/tram/monorail) mapped below whose stop members
     overlap the app station list most (ties: track closest to
     the bundled station coords). One direction only — drawing
     both bores would double every line.
  2. Build a graph of the relation's member ways and take the
     shortest path between the first and last station anchors
     (loop lines via a mid waypoint + the closing leg). This
     drops depot/turnback spurs and fixes member ordering.
     Endpoints <=80 m apart get a penalised straight connector
     (a few relations have small gaps between ways).
  3. Project every app station onto that path (anchor = bundled
     latlng coord, else the OSM stop node) and slice the path
     into per-inter-station segments, so the route trace can
     hug the same geometry. Segment endpoints are the on-track
     projection points, NOT the station pins: at big interchange
     complexes the single pin can sit 100-400 m from a given
     line's track, and rubber-sheeting the track to the pin
     would falsify the alignment.
  4. Douglas-Peucker simplify at 2.5 m, round to 6 dp (~0.1 m).
     Coordinates stay WGS-84, same datum as latlng-*.json;
     RealMapView converts to GCJ-02 for display like the pins.

Construction lines （北京 22号线/京雄快线） have no usable OSM
route relation in the Beijing extract (22号线： none; 京雄 R1
relation 17775265: 11 of 13 member ways outside the extract),
so they keep the Catmull-Rom fallback in the construction map.

Usage (needs pyosmium: pip install osmium):
  python3 web/gen_track_geo.py beijing.osm.pbf shanghai.osm.pbf
Writes web/track/track-bj.json and web/track/track-sh.json and
prints a validation report (coverage, station offsets, flags).
Re-run after downloading fresh extracts; do not hand-edit output.
"""
import json
import math
import os
import statistics
import sys
from collections import defaultdict

import osmium

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# App line key -> predicate on OSM relation tags. Beijing refs are
# mostly the line number; named lines use their OSM ref/name.
def _ref(v):
    return lambda t: t.get("ref") == v

BJ_MAP = {k: _ref(k) for k in
          ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11",
           "13", "14", "15", "16", "17", "18", "19"]}
BJ_MAP.update({
    "12": lambda t: "12号线" in (t.get("name") or ""),
    "S1": _ref("S1;26"),
    "XJ": _ref("西郊"),
    "YZ": _ref("24;L2"),
    "T1": lambda t: t.get("ref") == "T1" and "亦庄" in (t.get("name") or ""),
    "CP": _ref("27"),
    "FS": _ref("25N"),
    "DAX": lambda t: "大兴机场线" in (t.get("name") or ""),
    "AP": _ref("L1"),
    "YF": _ref("25S"),
})
SH_MAP = {k: (lambda kk: lambda t: t.get("ref") == kk
              and t.get("network") == "上海地铁")(k)
          for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9",
                    "10", "11", "12", "13", "14", "15", "16",
                    "17", "18"]}
# Branch keys reuse the parent line's relations; stop-overlap
# scoring picks the branch variant, and slicing trims it to the
# branch's own first/last stations.
SH_MAP["5B"] = SH_MAP["5"]
SH_MAP["10B"] = SH_MAP["10"]
SH_MAP["11B"] = SH_MAP["11"]
SH_MAP["PJ"] = _ref("浦江")

# Loop lines whose routes.json has no "loop" flag (Shanghai 4):
# the closing segment exists in edges and in OSM.
EXTRA_LOOPS = {("sh", "4")}

STOP_ALIASES = {
    "首都机场2号航站楼": "2号航站楼",
    "首都机场3号航站楼": "3号航站楼",
    "木樨地（1号线）": "木樨地",
    "木樨地（16号线）": "木樨地",
}


def hav(a, b):
    r = 6371000.0
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    dp = math.radians(b[0] - a[0])
    dl = math.radians(b[1] - a[1])
    h = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(h))


def path_len(pts):
    return sum(hav(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def proj_on_seg(p, a, b):
    """(offset_m, t, projected_point) of p onto segment a-b."""
    kx = 111320.0 * math.cos(math.radians(a[0]))
    ky = 110540.0
    px, py = (p[1] - a[1]) * kx, (p[0] - a[0]) * ky
    bx, by = (b[1] - a[1]) * kx, (b[0] - a[0]) * ky
    l2 = bx * bx + by * by
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, (px * bx + py * by) / l2))
    return (math.hypot(px - t * bx, py - t * by), t,
            (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))


def norm_stop(name):
    if not name:
        return ""
    name = STOP_ALIASES.get(name, name)
    # Bilingual stop names (Macau/HK: 「媽閣 Barra」) — keep the
    # CJK part the app uses.
    if " " in name:
        head = name.split(" ", 1)[0]
        if any("\u4e00" <= ch <= "\u9fff" for ch in head):
            name = head
    return name


class Extract:
    """Route relations + their member ways/stop nodes from a PBF."""

    def __init__(self, pbf):
        self.rels = []
        handler = self

        class RelH(osmium.SimpleHandler):
            def relation(self, r):
                t = dict(r.tags)
                if (t.get("type") == "route" and t.get("route") in
                        ("subway", "light_rail", "tram", "monorail")):
                    handler.rels.append({
                        "id": r.id, "tags": t,
                        "members": [(m.type, m.ref, m.role)
                                    for m in r.members]})
        RelH().apply_file(pbf)
        want_ways = set()
        want_nodes = set()
        for r in self.rels:
            for typ, ref, _role in r["members"]:
                (want_ways if typ == "w" else want_nodes).add(ref)
        self.ways = {}

        class WayH(osmium.SimpleHandler):
            def way(self, w):
                if w.id in want_ways:
                    try:
                        coords = [(n.lat, n.lon) for n in w.nodes]
                    except Exception:
                        coords = []
                    if len(coords) >= 2:
                        handler.ways[w.id] = coords
        WayH().apply_file(pbf, locations=True)
        self.stop_nodes = {}

        class NodeH(osmium.SimpleHandler):
            def node(self, n):
                if n.id in want_nodes and n.tags.get("name"):
                    handler.stop_nodes[n.id] = (
                        norm_stop(n.tags.get("name")),
                        (n.location.lat, n.location.lon))
        NodeH().apply_file(pbf)

    def rel_stops(self, rel):
        """[(station_name, coord)] from stop-role node members."""
        out = []
        for typ, ref, role in rel["members"]:
            if typ == "n" and "stop" in role and ref in self.stop_nodes:
                out.append(self.stop_nodes[ref])
        return out

    def rel_ways(self, rel):
        return [self.ways[ref] for typ, ref, role in rel["members"]
                if typ == "w" and role in ("", "forward", "backward", "route")
                and ref in self.ways]


class TrackGraph:
    """Member ways as edges between their endpoints."""

    def __init__(self, ways):
        self.edges = []          # (u, v, coords, length)
        self.adj = defaultdict(list)
        for coords in ways:
            u = (round(coords[0][0], 7), round(coords[0][1], 7))
            v = (round(coords[-1][0], 7), round(coords[-1][1], 7))
            idx = len(self.edges)
            self.edges.append((u, v, coords, path_len(coords)))
            self.adj[u].append((v, idx, False))
            self.adj[v].append((u, idx, True))
        # Penalised straight connectors for small gaps between
        # way endpoints that do not share an OSM node.
        ends = list(self.adj.keys())
        for i, a in enumerate(ends):
            for b in ends[i + 1:]:
                d = hav(a, b)
                if 0 < d <= 80:
                    idx = len(self.edges)
                    self.edges.append((a, b, [a, b], d * 2.0))
                    self.adj[a].append((b, idx, False))
                    self.adj[b].append((a, idx, True))

    def project(self, p):
        """Nearest point on any edge: (edge_idx, dist_from_u, offset, pt)."""
        best = None
        for idx, (_u, _v, coords, _ln) in enumerate(self.edges):
            acc = 0.0
            for i in range(len(coords) - 1):
                seg = hav(coords[i], coords[i + 1])
                off, t, pt = proj_on_seg(p, coords[i], coords[i + 1])
                if best is None or off < best[2]:
                    best = (idx, acc + t * seg, off, pt)
                acc += seg
        return best

    def _edge_slice(self, idx, s0, s1):
        """Geometry of edge idx between along-edge distances s0..s1
        (s0 may be > s1 for reverse travel)."""
        coords = self.edges[idx][2]
        lo, hi = min(s0, s1), max(s0, s1)
        pts = []
        acc = 0.0
        for i in range(len(coords) - 1):
            seg = hav(coords[i], coords[i + 1])
            a, b = acc, acc + seg
            if b >= lo and a <= hi and seg > 0:
                t0 = max(0.0, (lo - a) / seg)
                t1 = min(1.0, (hi - a) / seg)
                for t in (t0, t1):
                    pts.append((coords[i][0] + t * (coords[i + 1][0] - coords[i][0]),
                                coords[i][1] + t * (coords[i + 1][1] - coords[i][1])))
            acc = b
        # Dedupe consecutive duplicates from segment joints.
        out = []
        for p in pts:
            if not out or hav(out[-1], p) > 0.05:
                out.append(p)
        if s0 > s1:
            out.reverse()
        return out

    def path_between(self, pa, pb):
        """Shortest track path between two anchor projections
        (from project()). Returns polyline points or None."""
        import heapq
        ea, sa, _oa, pta = pa
        eb, sb, _ob, ptb = pb
        ua, va, _ca, la = self.edges[ea]
        ub, vb, _cb, lb = self.edges[eb]
        # Virtual start/target nodes wired to their edge endpoints.
        extra = {
            "S": [(ua, ("partial", ea, sa, 0.0), sa),
                  (va, ("partial", ea, sa, la), la - sa)],
            "T": [],
        }
        if ea == eb:
            extra["S"].append(("T", ("partial", ea, sa, sb), abs(sb - sa)))
        # Dijkstra from S; target reached via ub/vb + partial leg.
        dist = {"S": 0.0}
        prev = {}
        pq = [(0.0, 0, "S")]
        pq_seq = 0
        target_via = {ub: (sb, ("partial", eb, 0.0, sb)),
                      vb: (lb - sb, ("partial", eb, lb, sb))}
        best_t = None  # (total, node_or_None, final_leg)
        if ea == eb:
            best_t = (abs(sb - sa), None, ("partial", ea, sa, sb))
        while pq:
            d, _seq, node = heapq.heappop(pq)
            if d > dist.get(node, math.inf):
                continue
            if best_t and d >= best_t[0]:
                break
            if node in target_via:
                leg_cost, leg = target_via[node]
                if best_t is None or d + leg_cost < best_t[0]:
                    best_t = (d + leg_cost, node, leg)
            nbrs = extra.get(node, [])
            if node not in ("S", "T"):
                nbrs = nbrs + [(to, ("edge", idx, rev),
                                self.edges[idx][3])
                               for to, idx, rev in self.adj[node]]
            for to, leg, cost in nbrs:
                nd = d + cost
                if nd < dist.get(to, math.inf):
                    dist[to] = nd
                    prev[to] = (node, leg)
                    pq_seq += 1
                    heapq.heappush(pq, (nd, pq_seq, to))
        if best_t is None:
            return None
        # Reconstruct legs S -> ... -> node, then final leg.
        legs = [best_t[2]]
        node = best_t[1]
        while node is not None and node != "S":
            pnode, leg = prev[node]
            legs.append(leg)
            node = pnode
        legs.reverse()
        pts = []
        for leg in legs:
            if leg[0] == "partial":
                seg = self._edge_slice(leg[1], leg[2], leg[3])
            else:
                _u, _v, coords, _ln = self.edges[leg[1]]
                seg = list(reversed(coords)) if leg[2] else list(coords)
            for p in seg:
                if not pts or hav(pts[-1], p) > 0.05:
                    pts.append(p)
        if len(pts) < 2:
            pts = [pta, ptb]
        return pts


def slice_path(pts, s0, s1):
    """Sub-polyline of pts between along-path distances s0..s1."""
    out = []
    acc = 0.0
    for i in range(len(pts) - 1):
        seg = hav(pts[i], pts[i + 1])
        a, b = acc, acc + seg
        if b >= s0 and a <= s1 and seg > 0:
            t0 = max(0.0, (s0 - a) / seg)
            t1 = min(1.0, (s1 - a) / seg)
            for t in (t0, t1):
                out.append((pts[i][0] + t * (pts[i + 1][0] - pts[i][0]),
                            pts[i][1] + t * (pts[i + 1][1] - pts[i][1])))
        acc = b
    ded = []
    for p in out:
        if not ded or hav(ded[-1], p) > 0.05:
            ded.append(p)
    return ded


def simplify(pts, tol_m=2.5):
    """Douglas-Peucker in local metres; endpoints kept."""
    if len(pts) <= 2:
        return pts
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        i0, i1 = stack.pop()
        if i1 <= i0 + 1:
            continue
        worst, wi = -1.0, None
        for i in range(i0 + 1, i1):
            off, _t, _p = proj_on_seg(pts[i], pts[i0], pts[i1])
            if off > worst:
                worst, wi = off, i
        if worst > tol_m:
            keep[wi] = True
            stack.append((i0, wi))
            stack.append((wi, i1))
    return [p for p, k in zip(pts, keep) if k]


def build_city(code, pbf, routes_path, latlng_path, line_map, ex=None):
    routes = json.load(open(os.path.join(ROOT, routes_path)))
    latlng = json.load(open(os.path.join(ROOT, latlng_path)))
    if ex is None:
        ex = Extract(pbf)
    out_lines = {}
    report = []
    stop_cache = {}
    for key, line in routes["lines"].items():
        stations = line["stations"]
        if line_map is None:
            # Auto mode (all cities, user 2026-12-13 「全部更换」):
            # every route relation in the province extract is a
            # candidate; stop-name overlap + median pin offset
            # pick the match. No hand map per city.
            cands = ex.rels
        else:
            pred = line_map.get(key)
            cands = [r for r in ex.rels if pred and pred(r["tags"])]
        scored = []
        for r in cands:
            if r["id"] not in stop_cache:
                names = set()
                for name, _c in ex.rel_stops(r):
                    names.add(name)
                    if name.endswith("站"):
                        names.add(name[:-1])
                stop_cache[r["id"]] = names
            overlap = len(stop_cache[r["id"]] & set(stations))
            if line_map is None and overlap < 2:
                continue
            scored.append((overlap, 0, r))
        # Median pin offset only as tie-break among the best
        # overlaps (computing it for every candidate in a big
        # province extract dominated the runtime).
        if scored:
            best_ov = max(s[0] for s in scored)
            scored = [s for s in scored if s[0] >= best_ov - 1]
            refined = []
            for overlap, _z, r in scored:
                ways = ex.rel_ways(r)
                if not ways:
                    continue
                offs = []
                for s in stations:
                    if s in latlng:
                        p = tuple(latlng[s])
                        offs.append(min(
                            proj_on_seg(p, w[i], w[i + 1])[0]
                            for w in ways for i in range(len(w) - 1)))
                med = statistics.median(offs) if offs else 9999
                refined.append((overlap, -med, r))
            scored = refined
        if not scored:
            report.append(f"{key} {line['name']}: NO OSM RELATION")
            continue
        scored.sort(key=lambda x: (x[0], x[1]), reverse=True)
        overlap, _negmed, rel = scored[0]
        if line_map is None and overlap < max(2, 0.3 * len(stations)) \
                and -_negmed > 500:
            report.append(f"{key} {line['name']}: NO OSM RELATION "
                          f"(best overlap {overlap}/{len(stations)}, "
                          f"medOff {-_negmed:.0f}m)")
            continue
        stops = dict(ex.rel_stops(rel))
        graph = TrackGraph(ex.rel_ways(rel))
        # Anchor per station for slicing: bundled latlng coord or
        # the OSM stop node, whichever sits closer to this line's
        # track. At big interchange complexes the single bundled
        # pin can be 100-500 m from a given line's track (and a
        # few bundled coords are simply off, e.g. 丰台南路);
        # slicing at the pin's projection would put the segment
        # boundary in the wrong place. The pin itself is never
        # moved — its offset is only reported.
        anchors = {}
        pin_off = {}
        for s in stations:
            cands = []
            if s in latlng:
                c = tuple(latlng[s])
                pin_off[s] = graph.project(c)[2]
                cands.append(c)
            for name in (s, s + "站"):
                if name in stops:
                    cands.append(stops[name])
                    break
            if cands:
                # A pin can lie ON the track but at the wrong
                # place along it （丰台南路 pin is ~1 km north of
                # the station, on the line itself), so offset
                # alone must not win over the OSM stop: when pin
                # and stop disagree by >400 m and the stop is on
                # the track, trust the stop for slicing.
                stop_c = cands[-1] if len(cands) > 1 or s not in latlng else None
                if (stop_c is not None and s in latlng
                        and hav(tuple(latlng[s]), stop_c) > 400
                        and graph.project(stop_c)[2] < 150):
                    anchors[s] = stop_c
                else:
                    anchors[s] = min(cands,
                                     key=lambda c: graph.project(c)[2])
        missing_anchor = [s for s in stations if s not in anchors]
        loop = bool(line.get("loop")) or (code, key) in EXTRA_LOOPS
        first, last = stations[0], stations[-1]
        if not loop and first in anchors and last in anchors \
                and len(stations) > 15:
            # Ring lines without a loop flag （哈尔滨3/西安8/重庆
            # 环线/武汉12/郑州5): first and last stations are
            # neighbours on the ring, far along the station list.
            straight = sum(
                hav(anchors[a], anchors[b])
                for a, b in zip(stations, stations[1:])
                if a in anchors and b in anchors)
            if straight > 20000 and \
                    hav(anchors[first], anchors[last]) < 3000:
                loop = True
        if first not in anchors or last not in anchors:
            report.append(f"{key} {line['name']}: terminus anchor missing "
                          f"{missing_anchor}")
            continue
        if loop:
            # Quarter waypoints in app station order: first->mid
            # alone would take whichever arc is shorter, which
            # can be the opposite direction of the app order.
            n = len(stations)
            wp = [stations[0], stations[n // 4], stations[n // 2],
                  stations[3 * n // 4], stations[-1], stations[0]]
            legs = list(zip(wp, wp[1:]))
        else:
            legs = [(first, last)]
        pts = []
        ok = True
        for a, b in legs:
            leg_pts = graph.path_between(graph.project(anchors[a]),
                                         graph.project(anchors[b]))
            if not leg_pts:
                ok = False
                break
            for p in leg_pts:
                if not pts or hav(pts[-1], p) > 0.05:
                    pts.append(p)
        if not ok or len(pts) < 2:
            report.append(f"{key} {line['name']}: NO PATH rel={rel['id']}")
            continue
        # Cumulative distance + station projections (monotonic).
        cum = [0.0]
        for i in range(len(pts) - 1):
            cum.append(cum[-1] + hav(pts[i], pts[i + 1]))
        total = cum[-1]
        straight = sum(
            hav(anchors[a], anchors[b])
            for a, b in zip(stations, stations[1:])
            if a in anchors and b in anchors)
        med_off = (statistics.median(pin_off.values())
                   if pin_off else 0)
        if straight > 5000 and total < 0.5 * straight \
                and med_off > 300:
            # Wrong relation (e.g. Guangzhou 12, pins km away):
            # a falsified alignment is worse than smoothing.
            # Branch-appended station lists (Guangzhou 3/14)
            # inflate `straight` but pins sit on the track.
            report.append(f"{key} {line['name']}: REJECTED path "
                          f"{total / 1000:.1f}km vs straight "
                          f"{straight / 1000:.1f}km rel={rel['id']}")
            continue
        s_of = {}
        off_of = {}
        flags = []
        prev_s = 0.0
        for s in stations:
            if s not in anchors:
                continue
            p = anchors[s]
            best = None       # (offset, s) unconstrained
            best_mono = None  # (offset, s) with s >= prev_s - 30
            for i in range(len(pts) - 1):
                off, t, _pt = proj_on_seg(p, pts[i], pts[i + 1])
                s_here = cum[i] + t * (cum[i + 1] - cum[i])
                if best is None or off < best[0]:
                    best = (off, s_here)
                if s_here >= prev_s - 30 and (
                        best_mono is None or off < best_mono[0]):
                    best_mono = (off, s_here)
            chosen = best_mono or best
            if chosen[0] > 600 and s not in (stations[0], stations[-1]):
                flags.append(f"{s} anchor {chosen[0]:.0f}m from track; "
                             f"slice point interpolated")
                continue
            if best and chosen and best[1] < prev_s - 30:
                flags.append(f"{s} projects {prev_s - best[1]:.0f}m behind "
                             f"previous station (off {best[0]:.0f}m), "
                             f"using monotonic point off {chosen[0]:.0f}m")
            s_of[s] = max(chosen[1], prev_s)
            off_of[s] = chosen[0]
            prev_s = s_of[s]
        # Interpolate s for unanchored interior stations.
        for i, s in enumerate(stations):
            if s in s_of:
                continue
            prev_i = next((j for j in range(i - 1, -1, -1)
                           if stations[j] in s_of), None)
            next_i = next((j for j in range(i + 1, len(stations))
                           if stations[j] in s_of), None)
            if prev_i is not None and next_i is not None:
                frac = (i - prev_i) / (next_i - prev_i)
                s_of[s] = s_of[stations[prev_i]] + frac * (
                    s_of[stations[next_i]] - s_of[stations[prev_i]])
                off_of[s] = pin_off.get(s, 0)
        pairs = list(zip(stations, stations[1:]))
        if loop:
            pairs.append((last, first))
        segs = {}
        for a, b in pairs:
            if a not in s_of:
                continue
            s0 = s_of[a]
            s1 = s_of[b] if b in s_of else None
            if loop and (a, b) == (last, first):
                s1 = total
            if s1 is None or s1 - s0 < 1:
                flags.append(f"segment {a}>{b} skipped "
                             f"(s {s0:.0f}..{s1})")
                continue
            seg_pts = slice_path(pts, s0, s1)
            if len(seg_pts) < 2:
                flags.append(f"segment {a}>{b} empty slice")
                continue
            seg_len = path_len(seg_pts)
            if a in anchors and b in anchors:
                straight = hav(anchors[a], anchors[b])
                if straight > 200 and not (0.7 <= seg_len / straight <= 1.9):
                    flags.append(f"segment {a}>{b} len {seg_len:.0f}m vs "
                                 f"straight {straight:.0f}m "
                                 f"(ratio {seg_len / straight:.2f})")
            seg_pts = simplify(seg_pts)
            segs[f"{a}>{b}"] = [[round(p[0], 6), round(p[1], 6)]
                                for p in seg_pts]
        npts = sum(len(v) for v in segs.values())
        offs = sorted(pin_off.items(), key=lambda kv: -kv[1])
        report.append(
            f"{key:4} {line['name']:8} rel={rel['id']} "
            f"stops {overlap}/{len(stations)} segs {len(segs)}/{len(pairs)} "
            f"pts={npts} len={total / 1000:.1f}km "
            f"pinOff med={(statistics.median(pin_off.values()) if pin_off else 0):.0f}m "
            f"max={(offs[0][1] if offs else 0):.0f}m({offs[0][0] if offs else '-'})"
            + (f" noAnchor={missing_anchor}" if missing_anchor else "")
            + "".join(f"\n     FLAG {f}" for f in flags)
            + "".join(f"\n     PIN>150m {s} {o:.0f}m"
                      for s, o in offs if o > 150))
        if segs:
            out_lines[key] = {"rel": rel["id"], "segs": segs}
    return out_lines, report


def main():
    bj_pbf, sh_pbf = sys.argv[1], sys.argv[2]
    meta = {
        "source": "OpenStreetMap contributors (ODbL 1.0), "
                  "https://www.openstreetmap.org/copyright",
        "extract": "download.openstreetmap.fr province extracts "
                   "(beijing.osm.pbf / shanghai.osm.pbf), "
                   "2026-12-09 snapshot",
        "datum": "WGS-84 (same as latlng-*.json); display converts "
                 "to GCJ-02 in RealMapView",
        "generator": "web/gen_track_geo.py",
    }
    for code, pbf, routes_p, latlng_p, line_map in [
            ("bj", bj_pbf, "web/routes.json",
             "web/latlng/latlng-bj.json", BJ_MAP),
            ("sh", sh_pbf, "web/shanghai/routes.json",
             "web/latlng/latlng-sh.json", SH_MAP)]:
        lines, report = build_city(code, pbf, routes_p, latlng_p, line_map)
        print(f"==== {code}")
        print("\n".join(report))
        out = {"city": code, "meta": meta, "lines": lines}
        dst = os.path.join(ROOT, "web", "track", f"track-{code}.json")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "w", encoding="utf-8") as f:
            json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
        print(f"wrote {dst} {os.path.getsize(dst)} bytes, "
              f"{len(lines)} lines")


if __name__ == "__main__":
    main()
