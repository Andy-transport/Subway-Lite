#!/usr/bin/env python3
"""Generate Beijing station-structure geometry for the real map
(web/structure-geo/structure-bj.json, loaded by RealMapView).

User ruling 2026-12-21: opened stations only; a real OSM
platform/station face draws as the real face, a platform edge
line draws as a widened schematic band (dashed in the app, so
the schematic never reads as surveyed geometry). Later the
same day the user reversed "no data stays blank" （留空的站
都大概画，虚线标估算）: a station+line with no OSM geometry
gets an estimated outline (kind="est", EST_LENGTH_M x
EST_WIDTH_M, centred on its own line's track along the track
tangent, short-dashed with near-zero fill in the app so it
never reads as surveyed geometry or as an edge band). The
estimate's centre is the bundled pin projected onto the
line's adjacent track — for an offset interchange box
（平安里 19号线， ~414 m from the shared pin) the along-track
position is therefore itself estimated, which is exactly
what the est styling says. Unopened/deferred stations still
get nothing (none are in routes.json; the app additionally
suppresses deferred-opening stations per line). Each
geometry carries the
app line key it belongs to so the app strokes/fills it in that
line's own colour. Unopened/construction geometry is excluded
here, and the app additionally suppresses deferred-opening
stations per line. Nothing is traced from Amap's station bodies.

Source: local OSM extract ~/workspace/osm-extracts/beijing.osm.pbf
(OpenStreetMap France province extract, 2026-12-16 snapshot —
same source as the bundled track geometry).
Data (c) OpenStreetMap contributors, ODbL 1.0
(https://www.openstreetmap.org/copyright); attribution lives in
the privacy policy / third-party list like the track data, and
the derived file is share-alike.

Geometry taken (C46 recovery audit, 2026-12-21 — the C45
tag guards were killing real station bodies: 南锣鼓巷/金安桥
named station faces carry no subway marker, 苹果园 1号线 /
北土城 8号线 / 军事博物馆 9号线 platform edges are tagged
train=yes, 前门 platform edges are railway=platform_edge,
and 纪家庙/十里河/白堆子/石榴庄 station bodies still carry
a stale construction=yes from when they were mapped):
  face: closed way, railway/public_transport=platform, or a
        station-body face (building=train_station /
        transportation / yes, public_transport=station, or
        railway=station). A named non-platform face must be
        named for the station it lands on （入口 buildings
        named e.g. 西黄村站B口 are rejected); national-rail
        station houses （北京西站/清河站/北京南站， 490-860 m)
        are rejected by the size caps below. Bus/parking
        station faces are rejected outright.
  edge: open way, railway/public_transport=platform or
        railway=platform_edge; widened to a +-6 m ribbon
        here, kind="edge" so the app dashes it. train=yes
        is no longer a blanket reject: mainline platforms
        (420-570 m) die on the size caps, metro platforms
        tagged train=yes (80-145 m) survive validation.
  A stale construction=yes tag no longer rejects a closed
  face either; railway=construction/proposed and a future
  opening_date still do, and the app suppresses
  deferred-opening stations per line on top of this.
Assignment: nearest operating station (routes.json + latlng-bj)
within 250 m of the geometry; a geometry named for a different
operating station never lands on this one. Line attribution is
per-line geometric matching (C45, after C44 device faults:
王府井 1号线 horizontal platform edges dyed 8号线 green, 西单
a vertical 4号线 edge dyed 1号线 red): every serving line is
scored by centre distance to its adjacent track polyline
(web/track/track-bj.json) plus principal-axis vs track-tangent
angle difference — centroid distance alone cannot attribute a
geometry centred on an interchange crossing, where both lines
pass within metres. When the centre projects beyond the end
of the track polyline (truncated track data, e.g. 首都机场线
3号航站楼， whose track segment ends 277 m short of the
platform), the lateral distance to the track line is used
instead of the longitudinal gap. An OSM ref naming a serving
line is only a tie-break bonus, never an override. A geometry
no serving line matches (centre >80 m from the track, axis
>35 degrees off an elongated or over-wide geometry,
ambiguous between two crossing lines, or outside the hard
size caps) is dropped — blank, never dyed a guessed line's
colour. Hard caps: principal length 40-540 m for a
station-body face (40-340 m for a platform face — longer
is a mainline platform), face width <=120 m
(whole-complex outlines and fragments are not a platform
box).

One ring per station+line, capped and centred on its track
(C46, after the C45 东四十条 device fault: two platform-edge
bands per line drew as a double dashed ring with the track
hugging one side, the 2号线/3号线 rings stacking in a cross):
per station+line, far outliers (centre >30 m off the track
while a sibling sits within 30 m — 国贸 10号线's second edge
73 m out) are dropped, a real face wins over edge bands
（真面优先）, non-parallel leftovers are dropped, and the
remaining parallel geometries merge into ONE outline — a
single face keeps its real polygon, merged geometries draw
their extent envelope, edge bands merge into one dashed
envelope. Every outline is then capped at 260 m long x
60 m wide (C45 distribution: length p90 188 m / p95 243 m,
face width p90 43 m / p95 61 m — the caps only bite the
tail) by clipping in the principal-axis frame, and its
width is centred on the line's track (clipped/recentred
when the track would hug an edge), so the track never runs
along the box edge. Oversize-but-real bodies （草桥大兴机场线
274x87 m) are clipped to the cap, not dropped.

No pyosmium in this environment, so the PBF is parsed directly
(protobuf wire format + zlib, stdlib only).

Usage: python3 web/gen_station_structure_bj.py [beijing.osm.pbf]
Writes web/structure-geo/structure-bj.json and prints coverage.
"""
import json
import math
import os
import struct
import sys
import zlib
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBF = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/workspace/osm-extracts/beijing.osm.pbf")

# ---------------------------------------------------------------- PBF

def _varint(buf, i):
    shift = 0
    val = 0
    while True:
        b = buf[i]
        i += 1
        val |= (b & 0x7F) << shift
        if not b & 0x80:
            return val, i
        shift += 7


def _fields(buf):
    """Protobuf message -> {field_no: [int|bytes, ...]}.
    Packed repeated fields stay as one bytes value; callers
    unpack with _packed()."""
    out = defaultdict(list)
    i, n = 0, len(buf)
    while i < n:
        key, i = _varint(buf, i)
        field, wire = key >> 3, key & 7
        if wire == 0:
            val, i = _varint(buf, i)
            out[field].append(val)
        elif wire == 2:
            ln, i = _varint(buf, i)
            out[field].append(buf[i:i + ln])
            i += ln
        elif wire == 5:
            out[field].append(buf[i:i + 4])
            i += 4
        elif wire == 1:
            out[field].append(buf[i:i + 8])
            i += 8
        else:
            raise ValueError(f"bad wire type {wire}")
    return out


def _packed(buf, zigzag=False):
    vals, i = [], 0
    while i < len(buf):
        v, i = _varint(buf, i)
        if zigzag:
            v = (v >> 1) ^ -(v & 1)
        vals.append(v)
    return vals


def _delta(vals):
    out, acc = [], 0
    for v in vals:
        acc += v
        out.append(acc)
    return out


def parse_pbf(path):
    """Return (nodes {id: (lat, lon)}, ways [(id, tags, refs)]).
    Only ways whose tags can be platform/station geometry are
    kept; node coords are all kept (ways reference them)."""
    data = open(path, "rb").read()
    nodes = {}
    ways = []
    pos = 0
    while pos < len(data):
        hlen = struct.unpack(">I", data[pos:pos + 4])[0]
        pos += 4
        header = _fields(data[pos:pos + hlen])
        pos += hlen
        btype = header[1][0].decode()
        dsize = header[3][0]
        blob = _fields(data[pos:pos + dsize])
        pos += dsize
        if btype != "OSMData":
            continue
        raw = blob[1][0] if 1 in blob else zlib.decompress(blob[3][0])
        block = _fields(raw)
        strings = [s.decode("utf-8", "replace")
                   for s in _fields(block[1][0])[1]]
        gran = block.get(17, [100])[0]
        lat_off = block.get(19, [0])[0]
        lon_off = block.get(20, [0])[0]
        # lat_offset/lon_offset are int64 (signed varint).
        for name in ("lat_off", "lon_off"):
            v = locals()[name]
            if v >= 1 << 63:
                locals()[name] = v - (1 << 64)
        lat_off = lat_off - (1 << 64) if lat_off >= 1 << 63 else lat_off
        lon_off = lon_off - (1 << 64) if lon_off >= 1 << 63 else lon_off

        def coord(lat_v, lon_v):
            return (1e-9 * (lat_off + gran * lat_v),
                    1e-9 * (lon_off + gran * lon_v))

        for group_raw in block.get(2, []):
            group = _fields(group_raw)
            for dense_raw in group.get(2, []):  # DenseNodes
                dense = _fields(dense_raw)
                ids = _delta(_packed(dense[1][0], zigzag=True))
                lats = _delta(_packed(dense[8][0], zigzag=True))
                lons = _delta(_packed(dense[9][0], zigzag=True))
                for nid, la, lo in zip(ids, lats, lons):
                    nodes[nid] = coord(la, lo)
            for node_raw in group.get(1, []):  # plain Nodes
                node = _fields(node_raw)
                la = node[8][0]
                lo = node[9][0]
                la = (la >> 1) ^ -(la & 1)
                lo = (lo >> 1) ^ -(lo & 1)
                nodes[node[1][0]] = coord(la, lo)
            for way_raw in group.get(3, []):
                way = _fields(way_raw)
                if 2 not in way:
                    continue
                keys = _packed(way[2][0])
                vals = _packed(way[3][0])
                tags = {strings[k]: strings[v]
                        for k, v in zip(keys, vals)}
                if not _candidate(tags):
                    continue
                refs = _delta(_packed(way[8][0], zigzag=True))
                wid = way[1][0]
                if wid >= 1 << 63:
                    wid -= 1 << 64
                ways.append((wid, tags, refs))
    return nodes, ways


def _candidate(tags):
    if tags.get("railway") in ("platform", "platform_edge") \
            or tags.get("public_transport") == "platform":
        return True
    if tags.get("building") in ("train_station", "transportation") \
            or tags.get("public_transport") == "station" \
            or tags.get("railway") == "station":
        return True
    return False


# ---------------------------------------------------------------- geo

def metres(p, ref):
    return ((p[1] - ref[1]) * 111320 * math.cos(math.radians(ref[0])),
            (p[0] - ref[0]) * 111320)


def dist_point_seg(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln2 = dx * dx + dy * dy
    t = 0 if ln2 == 0 else max(0, min(1, ((p[0] - a[0]) * dx
                                          + (p[1] - a[1]) * dy) / ln2))
    return math.hypot(p[0] - (a[0] + t * dx), p[1] - (a[1] + t * dy))


def dist_to_polyline(p, pts_m):
    if len(pts_m) == 1:
        return math.hypot(p[0] - pts_m[0][0], p[1] - pts_m[0][1])
    return min(dist_point_seg(p, a, b)
               for a, b in zip(pts_m, pts_m[1:]))


def nearest_on_polyline(p, pts_m):
    """(distance, tangent degrees mod 180, lateral distance,
    beyond-end flag, nearest point) for p against a polyline
    (local metres). Lateral distance is the perpendicular
    distance to the nearest segment's line; when p projects
    beyond a segment end (truncated track data, 首都机场线
    3号航站楼） attribution uses the lateral distance so a
    longitudinal data gap does not read as off-track."""
    best = (float("inf"), 0.0, float("inf"), False, p)
    for a, b in zip(pts_m, pts_m[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln2 = dx * dx + dy * dy
        t_raw = 0 if ln2 == 0 else ((p[0] - a[0]) * dx
                                     + (p[1] - a[1]) * dy) / ln2
        t = max(0, min(1, t_raw))
        q = (a[0] + t * dx, a[1] + t * dy)
        d = math.hypot(p[0] - q[0], p[1] - q[1])
        if d < best[0]:
            lateral = (abs((p[0] - a[0]) * dy - (p[1] - a[1]) * dx)
                       / math.sqrt(ln2)) if ln2 else d
            best = (d, math.degrees(math.atan2(dy, dx)) % 180,
                    lateral, t_raw < 0 or t_raw > 1, q)
    return best


# One-ring caps (C46): no station outline draws longer than
# 260 m or wider than 60 m. Basis: C45 packed distribution
# length p90 188 m / p95 243 m, face width p90 43 m /
# p95 61 m, so the caps only clip the oversize tail
# （草桥大兴机场线 274x87 m, 郝家府 342 m station body).
CAP_LENGTH_M = 260.0
CAP_WIDTH_M = 60.0

# Estimated outline size (C47, user 2026-12-21 留空大概画）:
# a typical platform box, inside the one-ring caps above.
# The app's runtime synthesis for a station+line missing
# from the packed file uses the same size (RealMapView
# computeStationOutlines), so packed and synthesised
# estimates draw identically.
EST_LENGTH_M = 180.0
EST_WIDTH_M = 28.0


def clip_rect(uv_pts, u_lo, u_hi, v_lo, v_hi):
    """Sutherland-Hodgman clip of a polygon in (u, v) frame
    coordinates to an axis-aligned rectangle."""
    def clip(pts, inside, intersect):
        if not pts:
            return pts
        out = []
        prev = pts[-1]
        prev_in = inside(prev)
        for cur in pts:
            cur_in = inside(cur)
            if cur_in != prev_in:
                out.append(intersect(prev, cur))
            if cur_in:
                out.append(cur)
            prev, prev_in = cur, cur_in
        return out

    def cross_u(bound):
        def f(a, b):
            t = (bound - a[0]) / (b[0] - a[0]) if b[0] != a[0] else 0
            return (bound, a[1] + t * (b[1] - a[1]))
        return f

    def cross_v(bound):
        def f(a, b):
            t = (bound - a[1]) / (b[1] - a[1]) if b[1] != a[1] else 0
            return (a[0] + t * (b[0] - a[0]), bound)
        return f

    pts = uv_pts
    pts = clip(pts, lambda p: p[0] >= u_lo, cross_u(u_lo))
    pts = clip(pts, lambda p: p[0] <= u_hi, cross_u(u_hi))
    pts = clip(pts, lambda p: p[1] >= v_lo, cross_v(v_lo))
    pts = clip(pts, lambda p: p[1] <= v_hi, cross_v(v_hi))
    return pts


def principal_axis(pts_m):
    """(centre, axis degrees mod 180, length, width) of a point
    set in local metres, by PCA extents. The centre is the
    vertex average — the same centre the app derives."""
    n = len(pts_m)
    cx = sum(p[0] for p in pts_m) / n
    cy = sum(p[1] for p in pts_m) / n
    sxx = sum((p[0] - cx) ** 2 for p in pts_m) / n
    syy = sum((p[1] - cy) ** 2 for p in pts_m) / n
    sxy = sum((p[0] - cx) * (p[1] - cy) for p in pts_m) / n
    tr = sxx + syy
    disc = math.sqrt(max(0.0, (sxx - syy) ** 2 + 4 * sxy * sxy))
    l1 = (tr + disc) / 2
    if abs(sxy) > 1e-9:
        vx, vy = l1 - syy, sxy
    elif sxx >= syy:
        vx, vy = 1.0, 0.0
    else:
        vx, vy = 0.0, 1.0
    ln = math.hypot(vx, vy) or 1.0
    vx, vy = vx / ln, vy / ln
    proj = [(p[0] - cx) * vx + (p[1] - cy) * vy for p in pts_m]
    perp = [-(p[0] - cx) * vy + (p[1] - cy) * vx for p in pts_m]
    return ((cx, cy), math.degrees(math.atan2(vy, vx)) % 180,
            max(proj) - min(proj), max(perp) - min(perp))


def angle_diff(a, b):
    d = abs(a - b) % 180
    return min(d, 180 - d)


def polyline_len(pts_m):
    return sum(math.hypot(b[0] - a[0], b[1] - a[1])
               for a, b in zip(pts_m, pts_m[1:]))


def polygon_area(pts_m):
    s = 0
    for a, b in zip(pts_m, pts_m[1:] + pts_m[:1]):
        s += a[0] * b[1] - b[0] * a[1]
    return abs(s) / 2


def simplify(pts, tol_m):
    """Douglas-Peucker in local metres, endpoints kept."""
    if len(pts) <= 2:
        return pts
    ref = pts[0]
    m = [metres(p, ref) for p in pts]
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        dmax, imax = 0, -1
        for i in range(a + 1, b):
            d = dist_point_seg(m[i], m[a], m[b])
            if d > dmax:
                dmax, imax = d, i
        if dmax > tol_m:
            keep[imax] = True
            stack.append((a, imax))
            stack.append((imax, b))
    return [p for p, k in zip(pts, keep) if k]


def ribbon(pts, half_m=6.0):
    """Widen an open polyline to a closed band polygon
    (+-half_m, miter clamped) — the edge schematic."""
    ref = pts[0]
    m = [metres(p, ref) for p in pts]
    left, right = [], []
    for i, p in enumerate(m):
        if i == 0:
            d = (m[1][0] - p[0], m[1][1] - p[1])
        elif i == len(m) - 1:
            d = (p[0] - m[i - 1][0], p[1] - m[i - 1][1])
        else:
            d = (m[i + 1][0] - m[i - 1][0], m[i + 1][1] - m[i - 1][1])
        ln = math.hypot(*d) or 1
        nx, ny = -d[1] / ln, d[0] / ln
        left.append((p[0] + nx * half_m, p[1] + ny * half_m))
        right.append((p[0] - nx * half_m, p[1] - ny * half_m))
    kx = 111320 * math.cos(math.radians(ref[0]))
    ring = left + right[::-1]
    return [(ref[0] + y / 111320, ref[1] + x / kx) for x, y in ring]


# ---------------------------------------------------------------- main

REF_TO_LINE = {
    "Daxing Airport": "DAX", "大兴机场线": "DAX", "大兴机场": "DAX",
    "西郊": "XJ", "S1": "S1", "亦庄": "YZ", "L2": "YZ", "T1": "T1",
    "昌平": "CP", "房山": "FS", "燕房": "YF",
    "首都机场": "AP", "机场线": "AP", "AP": "AP",
}


def main():
    routes = json.load(open(os.path.join(ROOT, "web/routes.json")))["lines"]
    latlng = json.load(open(os.path.join(ROOT, "web/latlng/latlng-bj.json")))
    track = json.load(open(os.path.join(
        ROOT, "web/track/track-bj.json")))["lines"]

    serving = defaultdict(list)      # station -> [line keys]
    for key, line in routes.items():
        for name in line["stations"]:
            if key not in serving[name]:
                serving[name].append(key)
    stations = {n: tuple(latlng[n]) for n in serving if n in latlng}

    # Adjacent track polyline (metres around the station) per
    # station+line, for line attribution; chord fallback.
    def line_axis(name, key):
        line = routes[key]
        names = line["stations"]
        i = names.index(name)
        pts = []
        segs = track.get(key, {}).get("segs", {})
        if i > 0:
            pts += segs.get(f"{names[i-1]}>{name}") \
                or list(reversed(segs.get(f"{name}>{names[i-1]}", [])))
        if i + 1 < len(names):
            pts += segs.get(f"{name}>{names[i+1]}") \
                or list(reversed(segs.get(f"{names[i+1]}>{name}", [])))
        if not pts:
            for j in (i - 1, i, i + 1):
                if 0 <= j < len(names) and names[j] in latlng:
                    pts.append(latlng[names[j]])
        ref = stations[name]
        return [metres(tuple(p), ref) for p in pts]

    axes = {(n, k): line_axis(n, k)
            for n in stations for k in serving[n]}

    nodes, ways = parse_pbf(PBF)
    print(f"pbf: {len(nodes)} nodes, {len(ways)} candidate ways")

    geoms = []   # (kind, tags, coords)
    skipped = defaultdict(int)
    for wid, tags, refs in ways:
        coords = [nodes[r] for r in refs if r in nodes]
        if len(coords) < 2 or len(coords) != len(refs):
            skipped["missing-nodes"] += 1
            continue
        # A stale construction=yes on a closed station body
        # （纪家庙/十里河/白堆子/石榴庄， mapped while building
        # and never retagged) does not reject it — geometric
        # validation plus the app's deferred-opening gate
        # decide. Genuinely unopened geometry is still
        # excluded by railway=construction/proposed and a
        # future opening_date.
        if tags.get("railway") in ("construction", "proposed") \
                or tags.get("opening_date", "") > "2026-12-21":
            skipped["construction"] += 1
            continue
        # Bus/parking station faces share names with metro
        # stations and are never metro structure. train=yes
        # is NOT a blanket reject any more (C46): metro
        # platforms tagged train=yes （苹果园 1号线 128 m,
        # 北土城 8号线, 军事博物馆 9号线） were being killed,
        # while mainline platforms (420-570 m) die on the
        # size caps below either way.
        if tags.get("amenity") in ("bus_station", "parking"):
            skipped["bus-or-parking"] += 1
            continue
        closed = refs[0] == refs[-1] and len(refs) >= 4
        is_platform = tags.get("railway") in ("platform",
                                             "platform_edge") \
            or tags.get("public_transport") == "platform"
        if closed and is_platform:
            kind = "face"
        elif closed:
            # Station-body face. No subway marker is required
            # (C46: 南锣鼓巷/金安桥 named bodies carry none);
            # a named face must be named for the station it
            # lands on (checked after assignment, so entrance
            # buildings like 西黄村站B口 die), unnamed bodies
            # must pass size + track distance/direction
            # validation, and national-rail station houses
            # （北京西站 858 m, 清河站 567 m) die on size.
            if tags.get("building") in ("train_station",
                                        "transportation", "yes") \
                    or tags.get("public_transport") == "station" \
                    or tags.get("railway") == "station":
                kind = "face"
            else:
                skipped["closed-non-station"] += 1
                continue
        elif is_platform:
            kind = "edge"
        else:
            skipped["open-non-platform"] += 1
            continue
        pts = coords[:-1] if closed else coords
        ref = pts[0]
        m = [metres(p, ref) for p in pts]
        xs = [p[0] for p in m]
        ys = [p[1] for p in m]
        diag = math.hypot(max(xs) - min(xs), max(ys) - min(ys))
        if kind == "face":
            area = polygon_area(m)
            # A platform face over ~420 m diagonal is a
            # mainline platform （北京南/北京西/大兴机场
            # 450-610 m). A station-body face may run longer
            # （通运门 474 m, 北神树 460 m, 周家庄 412 m) and
            # is clipped to the 260 m draw cap later; the
            # 560 m / 60000 m2 caps still reject national-rail
            # station houses and whole-complex outlines.
            diag_cap = 420 if is_platform else 560
            area_cap = 45000 if is_platform else 60000
            if diag > diag_cap or area > area_cap or area < 60:
                skipped["face-size"] += 1
                continue
        else:
            if polyline_len(m) < 20 or polyline_len(m) > 340 \
                    or diag > 420:
                skipped["edge-size"] += 1
                continue
        geoms.append((kind, tags, pts))
    print(f"geometry kept: {len(geoms)} "
          f"(face {sum(1 for g in geoms if g[0]=='face')}, "
          f"edge {sum(1 for g in geoms if g[0]=='edge')}); "
          f"skipped {dict(skipped)}")

    # Spatial bucket of operating stations (~500 m cells).
    cell = 0.005
    buckets = defaultdict(list)
    for name, (la, lo) in stations.items():
        buckets[(int(la / cell), int(lo / cell))].append(name)

    def nearby(la, lo):
        ci, cj = int(la / cell), int(lo / cell)
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                yield from buckets.get((ci + di, cj + dj), [])

    out = defaultdict(list)   # station -> [{line, kind, coords}]
    seen = set()
    dropped = defaultdict(int)
    for kind, tags, pts in geoms:
        centroid = (sum(p[0] for p in pts) / len(pts),
                    sum(p[1] for p in pts) / len(pts))
        # Nearest operating station within 250 m of the geometry.
        best = None
        for name in nearby(*centroid):
            pin = stations[name]
            m = [metres(p, pin) for p in pts]
            d = dist_to_polyline((0, 0), m + ([m[0]] if kind == "face"
                                              else []))
            if d <= 250 and (best is None or d < best[0]):
                best = (d, name)
        if best is None:
            dropped["no-operating-station-250m"] += 1
            continue
        _, name = best
        gname = (tags.get("name") or "").strip()
        if gname and gname not in (name, name + "站") \
                and gname in serving:
            # Named for another operating station: only that
            # station may take it (and the 250 m test already
            # picked the nearer one, so this is a mismatch).
            dropped["named-other-station"] += 1
            continue
        if kind == "face" and gname \
                and gname not in (name, name + "站") \
                and tags.get("railway") != "platform" \
                and tags.get("public_transport") != "platform":
            # Named non-platform face that is not named for
            # this station: an entrance building （西黄村站B口）
            # or another building, not the station body.
            dropped["named-nonstation-face"] += 1
            continue
        # Line attribution: per-line distance + direction
        # matching (see module docstring). The geometry's
        # principal axis must run along its line's track and
        # its centre must sit on that track; an OSM ref is a
        # tie-break bonus only. No match = blank.
        lines = serving[name]
        pin = stations[name]
        gm = [metres(p, pin) for p in pts]
        centre, axis_deg, glen, gwid = principal_axis(gm)
        # Hard caps only reject complexes/fragments; an
        # oversize-but-real body is clipped to the 260x60
        # draw cap later, not dropped （郝家府 342 m,
        # 通运门 474 m, 草桥大兴机场线 274x87 m). A platform
        # face over 340 m is a mainline platform
        # （大兴机场 3、4站台 450 m, train=yes) even when it
        # sits parallel to the metro track.
        is_platform_face = kind == "face" and (
            tags.get("railway") == "platform"
            or tags.get("public_transport") == "platform")
        if glen < 40 or glen > 540 \
                or (is_platform_face and glen > 340) \
                or (kind == "face" and gwid > 120):
            dropped["size-cap"] += 1
            continue
        elongated = glen >= 1.8 * max(gwid, 1.0)
        ref_lines = set()
        for token in (tags.get("ref") or "").replace(";", ",").split(","):
            token = token.strip()
            cand = REF_TO_LINE.get(token, token)
            if cand in lines:
                ref_lines.add(cand)
        ranked = []
        for k in lines:
            axis = axes[(name, k)]
            if len(axis) < 2:
                continue
            dist, tangent, lateral, beyond, _q = \
                nearest_on_polyline(centre, axis)
            # Beyond the track polyline's end the gap is
            # longitudinal data truncation, not off-track:
            # judge by lateral distance （首都机场线
            # 3号航站楼 centre 260 m past the segment end,
            # 7 m lateral, axis parallel).
            adist = lateral if beyond else dist
            adiff = angle_diff(axis_deg, tangent)
            if adist > 80 or ((elongated or gwid > 60)
                              and adiff > 35):
                continue
            score = adist + (1.5 * adiff if elongated else 0)
            if k in ref_lines:
                score -= 15
            ranked.append((score, k, tangent, adist))
        if not ranked:
            # No track geometry to verify against at all and
            # a single serving line: the station assignment
            # (<=250 m, name guard) is the only evidence and
            # there is no second line to mis-dye it with.
            if len(lines) == 1 \
                    and len(axes[(name, lines[0])]) < 2:
                line, adist = lines[0], 0.0
            else:
                dropped["line-unattributable"] += 1
                continue
        else:
            ranked.sort()
            if len(ranked) > 1 \
                    and ranked[1][0] - ranked[0][0] <= 8 \
                    and angle_diff(ranked[0][2],
                                   ranked[1][2]) > 35:
                # Two crossing lines match about equally:
                # attributing either colour would be a guess.
                dropped["line-ambiguous"] += 1
                continue
            line, adist = ranked[0][1], ranked[0][3]
        poly = pts if kind == "face" else ribbon(simplify(pts, 1.5))
        poly = simplify(poly, 1.5)
        if len(poly) < 3:
            dropped["degenerate"] += 1
            continue
        coords = [[round(la, 6), round(lo, 6)] for la, lo in poly]
        sig = (name, line, kind, tuple(map(tuple, coords)))
        if sig in seen:
            continue
        seen.add(sig)
        # Internal fields for the one-ring merge below;
        # stripped before writing.
        out[name].append({
            "line": line, "kind": kind, "coords": coords,
            "_centre": centre, "_axis": axis_deg,
            "_len": glen, "_wid": gwid, "_dist": adist,
            "_pts_m": [metres(tuple(p), pin) for p in poly],
        })

    # One ring per station+line, capped and centred on its
    # track (C46; mirror of validatedStructureGeoms in
    # RealMapView.swift). 东四十条 C45 device fault: two
    # platform-edge bands per line drew as a double dashed
    # ring with the track hugging one side. Per station+line:
    #   1. far outliers (centre >30 m off the track while a
    #      sibling sits within 30 m, e.g. 国贸 10号线's second
    #      edge 73 m out) are dropped;
    #   2. a real face wins over edge bands （真面优先）;
    #   3. non-parallel leftovers (axis >20 degrees off the
    #      seed geometry) are dropped;
    #   4. the rest merge into ONE outline: a single face
    #      keeps its real polygon, merged geometries draw
    #      their extent envelope, a single edge band keeps
    #      its ribbon;
    #   5. the outline is capped at CAP_LENGTH_M x
    #      CAP_WIDTH_M by clipping in the principal-axis
    #      frame, with the width centred on the line's track
    #      so the track never hugs the box edge. A schematic
    #      edge band is shifted onto the track instead of
    #      clipped (clipping a 12 m band centred 15 m off
    #      the track would leave a sliver).
    merged_away = 0
    for name, gs in list(out.items()):
        pin = stations[name]
        kx = 111320 * math.cos(math.radians(pin[0]))

        def to_latlng(p_m):
            return [round(pin[0] + p_m[1] / 111320, 6),
                    round(pin[1] + p_m[0] / kx, 6)]

        by_line = defaultdict(list)
        for g in gs:
            by_line[g["line"]].append(g)
        rings = []
        for line, group in by_line.items():
            if any(g["_dist"] <= 30 for g in group):
                kept = [g for g in group if g["_dist"] <= 30]
                merged_away += len(group) - len(kept)
                group = kept
            faces = [g for g in group if g["kind"] == "face"]
            if faces:
                merged_away += len(group) - len(faces)
                group = faces
            # Seed = longest face / closest edge; keep only
            # geometries parallel to it.
            seed = max(group, key=lambda g: (g["_len"]
                                             if faces else
                                             -g["_dist"]))
            kept = [g for g in group
                    if angle_diff(g["_axis"], seed["_axis"]) <= 20]
            merged_away += len(group) - len(kept)
            group = kept
            kind = "face" if faces else "edge"
            all_pts = [p for g in group for p in g["_pts_m"]]
            centre, axis_deg, _l, _w = principal_axis(all_pts)
            rad = math.radians(axis_deg)
            u = (math.cos(rad), math.sin(rad))
            v = (-math.sin(rad), math.cos(rad))

            def frame(p):
                return ((p[0] - centre[0]) * u[0]
                        + (p[1] - centre[1]) * u[1],
                        (p[0] - centre[0]) * v[0]
                        + (p[1] - centre[1]) * v[1])

            def unframe(uv):
                return (centre[0] + uv[0] * u[0] + uv[1] * v[0],
                        centre[1] + uv[0] * u[1] + uv[1] * v[1])

            uv_all = [frame(p) for p in all_pts]
            u_lo = min(p[0] for p in uv_all)
            u_hi = max(p[0] for p in uv_all)
            v_lo = min(p[1] for p in uv_all)
            v_hi = max(p[1] for p in uv_all)
            # Track offset across the width: perpendicular
            # component of the nearest track point. The
            # longitudinal component is ignored, so a track
            # polyline ending short of the platform
            # (3号航站楼） still centres the width correctly.
            axis_pts = axes[(name, line)]
            if len(axis_pts) >= 2:
                _d, _t, _lat, _b, q = nearest_on_polyline(
                    centre, axis_pts)
                track_v = frame(q)[1]
            else:
                track_v = (v_lo + v_hi) / 2
            width = v_hi - v_lo
            orig_v_mid = (v_lo + v_hi) / 2
            # Centre the width on the track when it is over
            # the cap or the track would hug an edge
            # (margin <20% of the width on either side).
            margin = min(track_v - v_lo, v_hi - track_v)
            recentre = width > CAP_WIDTH_M \
                or margin < 0.2 * width
            half_w = min(width, CAP_WIDTH_M) / 2
            if recentre:
                v_lo, v_hi = track_v - half_w, track_v + half_w
            if u_hi - u_lo > CAP_LENGTH_M:
                mid = (u_lo + u_hi) / 2
                u_lo = mid - CAP_LENGTH_M / 2
                u_hi = mid + CAP_LENGTH_M / 2
            if len(group) == 1 and kind == "face":
                # Real polygon, clipped to the cap window.
                # Width is only clipped when over the cap,
                # centred on the track; a narrow platform
                # face beside its track （国展 119x7 m, centre
                # 7 m off) keeps its real shape — recentring
                # a clip window on the track would miss the
                # polygon entirely.
                uv = [frame(p) for p in group[0]["_pts_m"]]
                if width > CAP_WIDTH_M:
                    uv = clip_rect(uv, u_lo, u_hi,
                                   track_v - CAP_WIDTH_M / 2,
                                   track_v + CAP_WIDTH_M / 2)
                else:
                    uv = clip_rect(uv, u_lo, u_hi, -1e9, 1e9)
                poly_m = [unframe(p) for p in uv]
            elif len(group) == 1:
                # Single edge ribbon: shift across so the
                # track runs through its centre (shift capped
                # at 30 m; a band farther out than that was
                # already dropped as an outlier when a sibling
                # existed, and a sole band that far off is
                # left where OSM put it rather than invented
                # onto the track), then clip the length.
                shift = track_v - orig_v_mid \
                    if recentre \
                    and abs(track_v - orig_v_mid) <= 30 else 0.0
                uv = [(a, b + shift) for a, b in
                      (frame(p) for p in group[0]["_pts_m"])]
                # Length cap only; the band's own width is
                # kept (it is already <=~17 m).
                uv = clip_rect(uv, u_lo, u_hi, -1e9, 1e9)
                poly_m = [unframe(p) for p in uv]
            else:
                # Merged extent envelope: one rectangle.
                poly_m = [unframe(p) for p in
                          [(u_lo, v_lo), (u_hi, v_lo),
                           (u_hi, v_hi), (u_lo, v_hi)]]
            # Iterate the cap clip in the re-measured PCA
            # frame: clipping a diagonal face to 60 m in its
            # first frame can still measure 68 m wide on the
            # new principal axis （小红门）, and the app
            # re-measures with PCA, so the packed outline
            # must satisfy the caps under that measure.
            for _ in range(4):
                if len(poly_m) < 3:
                    break
                c2, ax2, len2, wid2 = principal_axis(poly_m)
                if len2 <= CAP_LENGTH_M + 0.5 \
                        and wid2 <= CAP_WIDTH_M + 0.5:
                    break
                rad2 = math.radians(ax2)
                u2 = (math.cos(rad2), math.sin(rad2))
                v2 = (-math.sin(rad2), math.cos(rad2))

                def frame2(p, c2=c2, u2=u2, v2=v2):
                    return ((p[0] - c2[0]) * u2[0]
                            + (p[1] - c2[1]) * u2[1],
                            (p[0] - c2[0]) * v2[0]
                            + (p[1] - c2[1]) * v2[1])

                uv2 = [frame2(p) for p in poly_m]
                u2_lo = min(p[0] for p in uv2)
                u2_hi = max(p[0] for p in uv2)
                if len2 > CAP_LENGTH_M + 0.5:
                    mid2 = (u2_lo + u2_hi) / 2
                    u2_lo = mid2 - CAP_LENGTH_M / 2
                    u2_hi = mid2 + CAP_LENGTH_M / 2
                else:
                    u2_lo, u2_hi = -1e9, 1e9
                if wid2 > CAP_WIDTH_M + 0.5 \
                        and len(axis_pts) >= 2:
                    _d, _t, _lat, _b, q2 = \
                        nearest_on_polyline(c2, axis_pts)
                    tv2 = frame2(q2)[1]
                    v2_lo = tv2 - CAP_WIDTH_M / 2
                    v2_hi = tv2 + CAP_WIDTH_M / 2
                elif wid2 > CAP_WIDTH_M + 0.5:
                    vs2 = [p[1] for p in uv2]
                    mid2 = (min(vs2) + max(vs2)) / 2
                    v2_lo = mid2 - CAP_WIDTH_M / 2
                    v2_hi = mid2 + CAP_WIDTH_M / 2
                else:
                    v2_lo, v2_hi = -1e9, 1e9
                uv2 = clip_rect(uv2, u2_lo, u2_hi, v2_lo, v2_hi)
                poly_m = [(c2[0] + a * u2[0] + b * v2[0],
                           c2[1] + a * u2[1] + b * v2[1])
                          for a, b in uv2]
            if len(poly_m) < 3:
                merged_away += len(group)
                continue
            coords = [to_latlng(p) for p in poly_m]
            # Drop consecutive duplicates from rounding.
            coords = [c for i, c in enumerate(coords)
                      if i == 0 or c != coords[i - 1]]
            if len(coords) < 3:
                merged_away += len(group)
                continue
            rings.append({"line": line, "kind": kind,
                          "coords": coords})
        if rings:
            out[name] = rings
        else:
            del out[name]
    print(f"one-ring merge: {merged_away} geometries "
          f"merged/dropped")

    # Estimated outlines (C47): every opened station+line
    # still without a ring gets one estimated box, centred
    # on its own line's track along the track tangent
    # (user 2026-12-21 留空大概画，虚线标估算）. Centre =
    # the bundled pin projected onto the adjacent track
    # polyline (unclamped along the tangent, so a track
    # slice ending short of the platform — 香山/蓟门桥
    # 昌平线 — still centres the box at the pin's
    # along-track position instead of the slice end).
    # Guards: no coordinate or no axis geometry -> stays
    # blank; centre >500 m from the pin is a track-data
    # error / borrowed coordinate, not an estimate -> blank
    # (same 500 m gate as the app's platform points).
    # Deferred/unopened stations are not in routes.json and
    # the app suppresses them per line on top of this.
    est_added = 0
    est_blank = []
    for name, keys in serving.items():
        have = {g["line"] for g in out.get(name, [])}
        for key in keys:
            if key in have:
                continue
            if name not in stations:
                est_blank.append(f"{name}{key}(no-coord)")
                continue
            pin = stations[name]
            axis_pts = axes.get((name, key), [])
            if len(axis_pts) < 2:
                est_blank.append(f"{name}{key}(no-axis)")
                continue
            dist, tangent, _lat, _beyond, q = \
                nearest_on_polyline((0.0, 0.0), axis_pts)
            if dist > 500:
                est_blank.append(
                    f"{name}{key}(track-{dist:.0f}m)")
                continue
            rad = math.radians(tangent)
            u = (math.cos(rad), math.sin(rad))
            v = (-math.sin(rad), math.cos(rad))
            # Unclamped projection of the pin (origin) onto
            # the tangent line through the nearest point.
            along = -q[0] * u[0] - q[1] * u[1]
            centre = (q[0] + along * u[0],
                      q[1] + along * u[1])
            kx = 111320 * math.cos(math.radians(pin[0]))
            hl, hw = EST_LENGTH_M / 2, EST_WIDTH_M / 2
            coords = []
            for a, b in ((hl, hw), (-hl, hw),
                         (-hl, -hw), (hl, -hw)):
                p = (centre[0] + a * u[0] + b * v[0],
                     centre[1] + a * u[1] + b * v[1])
                coords.append(
                    [round(pin[0] + p[1] / 111320, 6),
                     round(pin[1] + p[0] / kx, 6)])
            out[name].append({"line": key, "kind": "est",
                              "coords": coords})
            est_added += 1
    print(f"estimated outlines: {est_added} added, "
          f"{len(est_blank)} still blank {est_blank}")

    face_stations = {n for n, gs in out.items()
                     if any(g["kind"] == "face" for g in gs)}
    edge_stations = {n for n, gs in out.items()
                     if any(g["kind"] == "edge" for g in gs)}
    est_only = {n for n, gs in out.items()
                if all(g["kind"] == "est" for g in gs)}
    edge_only = {n for n, gs in out.items()
                 if n not in face_stations
                 and n not in est_only}
    ring_counts = defaultdict(int)
    for gs in out.values():
        for g in gs:
            ring_counts[g["kind"]] += 1
    station_lines = sum(len(set(v)) for v in serving.values())
    payload = {
        "city": "bj",
        "meta": {
            "source": "OpenStreetMap beijing extract 2026-12-16 "
                      "(download.openstreetmap.fr), platform/"
                      "station faces + platform edge lines",
            "license": "ODbL 1.0, (c) OpenStreetMap contributors",
            "kinds": "face = real OSM face (single) or merged "
                     "face extent envelope; edge = platform "
                     "edge line(s) widened +-6m and merged to "
                     "one envelope per station+line, schematic "
                     "(dashed in app); est = estimated outline "
                     "180x28m centred on the line's track along "
                     "its tangent where OSM has no geometry "
                     "(short-dashed, near-zero fill in app, "
                     "never surveyed geometry); every outline "
                     "capped 260x60m and centred on its line's "
                     "track",
            "openedOnly": True,
            "capLengthM": CAP_LENGTH_M,
            "capWidthM": CAP_WIDTH_M,
            "estLengthM": EST_LENGTH_M,
            "estWidthM": EST_WIDTH_M,
            "stationsTotal": len(serving),
            "stationsWithCoord": len(stations),
            "stationsFace": len(face_stations),
            "stationsEdgeOnly": len(edge_only),
            "stationsEstOnly": len(est_only),
            "stationsAny": len(out),
            "stationLinesTotal": station_lines,
            "ringsFace": ring_counts["face"],
            "ringsEdge": ring_counts["edge"],
            "ringsEst": ring_counts["est"],
        },
        "stations": {n: out[n] for n in sorted(out)},
    }
    dest_dir = os.path.join(ROOT, "web/structure-geo")
    os.makedirs(dest_dir, exist_ok=True)
    dest = os.path.join(dest_dir, "structure-bj.json")
    with open(dest, "w") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
    print(f"wrote {dest} ({os.path.getsize(dest)} bytes)")
    print(f"coverage: operating {len(serving)} stations "
          f"({len(stations)} with coord); face {len(face_stations)}, "
          f"edge-only {len(edge_only)}, est-only {len(est_only)}, "
          f"any {len(out)}, blank {len(serving) - len(out)}; "
          f"rings face {ring_counts['face']} / edge "
          f"{ring_counts['edge']} / est {ring_counts['est']} "
          f"of {station_lines} station-lines")
    print(f"dropped {dict(dropped)}")
    for probe in ("东四十条", "王府井", "西单", "东直门", "草桥",
                  "永安里", "南锣鼓巷", "金安桥", "前门",
                  "3号航站楼", "东坝北", "管庄路西口",
                  "平安里", "蓟门桥", "角门东", "香山",
                  "颐和园西门", "积水潭", "牡丹园"):
        gs = out.get(probe, [])
        print(probe, [(g["line"], g["kind"], len(g["coords"]))
                      for g in gs] or "blank")


if __name__ == "__main__":
    main()
