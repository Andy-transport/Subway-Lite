#!/usr/bin/env python3
"""Generate Beijing station-structure geometry for the real map
(web/structure-geo/structure-bj.json, loaded by RealMapView).

User ruling 2026-12-21: opened stations only; a real OSM
platform/station face draws as the real face, a platform edge
line draws as a widened schematic band (dashed in the app, so
the schematic never reads as surveyed geometry), and a station
with no OSM geometry stays blank. Each geometry carries the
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

Geometry taken, mirroring the 2026-12-21 sample audit
(~/workspace/proactivity/station-structure-sample-20261221):
  face: closed way, railway/public_transport=platform, or a
        station/building face carrying a subway marker
        (station=subway / subway=yes, or building=train_station
        + public_transport=station with a metro ref/name match —
        national-rail station houses are rejected by size caps
        and the name/ref guards below).
  edge: open way, railway/public_transport=platform; widened
        to a +-6 m ribbon here, kind="edge" so the app dashes it.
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
pass within metres. An OSM ref naming a serving line is only a
tie-break bonus, never an override. A geometry no serving line
matches (centre >80 m from the track, axis >35 degrees off an
elongated geometry, ambiguous between two crossing lines, or
outside the size caps below) is dropped — blank, never dyed a
guessed line's colour. Size caps: principal length 40-340 m,
face width <=100 m (whole-complex outlines and fragments are
not a platform box). After attribution, an edge band overlapped
by a real face of the same station+line is dropped (真面优先，
东直门 13号线 face+edge stacking), as are near-identical
duplicates (centres <=3 m, parallel).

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
    if tags.get("railway") == "platform" \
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
    """(distance, tangent degrees mod 180) of the nearest
    point on the polyline to p (local metres)."""
    best = (float("inf"), 0.0)
    for a, b in zip(pts_m, pts_m[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln2 = dx * dx + dy * dy
        t = 0 if ln2 == 0 else max(0, min(1, ((p[0] - a[0]) * dx
                                              + (p[1] - a[1]) * dy) / ln2))
        d = math.hypot(p[0] - (a[0] + t * dx), p[1] - (a[1] + t * dy))
        if d < best[0]:
            best = (d, math.degrees(math.atan2(dy, dx)) % 180)
    return best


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
        if tags.get("railway") in ("construction", "proposed") \
                or "construction" in tags \
                or tags.get("opening_date", "") > "2026-12-21":
            skipped["construction"] += 1
            continue
        # Mainline-rail platforms (train=yes, no subway marker)
        # and bus stations share names with metro interchanges
        # （北京西站/丰台站/朝阳站） — they are not metro station
        # structure and must not take a metro line's colour.
        if tags.get("amenity") == "bus_station" \
                or (tags.get("train") == "yes"
                    and tags.get("subway") != "yes"
                    and tags.get("station") != "subway"):
            skipped["mainline-or-bus"] += 1
            continue
        closed = refs[0] == refs[-1] and len(refs) >= 4
        is_platform = tags.get("railway") == "platform" \
            or tags.get("public_transport") == "platform"
        if closed and is_platform:
            kind = "face"
        elif closed:
            subway = tags.get("station") == "subway" \
                or tags.get("subway") == "yes" \
                or (tags.get("building") == "train_station"
                    and tags.get("public_transport") == "station"
                    and ((tags.get("name") or "") in serving
                         or (tags.get("ref") or "") in REF_TO_LINE
                         or (tags.get("ref") or "") in routes))
            if not subway:
                skipped["station-face-no-subway-marker"] += 1
                continue
            kind = "face"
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
            # Metro platform/station bodies run <= ~300 m
            # （草桥大兴机场线 279 m); 420 m cap rejects
            # mainline platforms and whole-complex outlines.
            if diag > 420 or area > 45000 or area < 60:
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
        if gname and gname != name and gname in serving \
                and name not in gname and gname not in name:
            # Named for another operating station: only that
            # station may take it (and the 250 m test already
            # picked the nearer one, so this is a mismatch).
            dropped["named-other-station"] += 1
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
        if glen < 40 or glen > 340 \
                or (kind == "face" and gwid > 100):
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
            dist, tangent = nearest_on_polyline(centre, axis)
            adiff = angle_diff(axis_deg, tangent)
            if dist > 80 or (elongated and adiff > 35):
                continue
            score = dist + (1.5 * adiff if elongated else 0)
            if k in ref_lines:
                score -= 15
            ranked.append((score, k, tangent))
        if not ranked:
            # No track geometry to verify against at all and
            # a single serving line: the station assignment
            # (<=250 m, name guard) is the only evidence and
            # there is no second line to mis-dye it with.
            if len(lines) == 1 \
                    and len(axes[(name, lines[0])]) < 2:
                line = lines[0]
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
            line = ranked[0][1]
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
        out[name].append({"line": line, "kind": kind, "coords": coords})

    # De-stack (东直门 13号线: two platform faces plus the
    # same platforms' edge bands all drew on top of each
    # other): per station+line, a real face wins over an edge
    # band it overlaps (parallel axes, edge centre within the
    # face's half-length), and near-identical duplicates
    # (centres <=3 m, parallel) keep one. Two genuine platform
    # edges of one line (centres farther apart) both stay.
    deduped = 0
    for name, gs in out.items():
        pin = stations[name]
        measured = []
        for g in gs:
            gm = [metres(tuple(p), pin) for p in g["coords"]]
            centre, axis_deg, glen, _ = principal_axis(gm)
            measured.append((g, centre, axis_deg, glen))
        measured.sort(key=lambda m: 0 if m[0]["kind"] == "face" else 1)
        kept = []
        for m in measured:
            dup = False
            for f in kept:
                if f[0]["line"] != m[0]["line"]:
                    continue
                if angle_diff(f[2], m[2]) > 20:
                    continue
                dc = math.hypot(f[1][0] - m[1][0],
                                f[1][1] - m[1][1])
                if f[0]["kind"] == "face" \
                        and m[0]["kind"] == "edge" \
                        and dc <= max(30.0, f[3] / 2):
                    dup = True
                    break
                if f[0]["kind"] == m[0]["kind"] and dc <= 3:
                    dup = True
                    break
            if dup:
                deduped += 1
            else:
                kept.append(m)
        out[name] = [m[0] for m in kept]
    out = {n: gs for n, gs in out.items() if gs}
    print(f"de-stacked: {deduped} geometries dropped")

    face_stations = {n for n, gs in out.items()
                     if any(g["kind"] == "face" for g in gs)}
    edge_only = {n for n, gs in out.items()
                 if n not in face_stations}
    payload = {
        "city": "bj",
        "meta": {
            "source": "OpenStreetMap beijing extract 2026-12-16 "
                      "(download.openstreetmap.fr), platform/"
                      "station faces + platform edge lines",
            "license": "ODbL 1.0, (c) OpenStreetMap contributors",
            "kinds": "face = real OSM face; edge = platform edge "
                     "line widened +-6m, schematic (dashed in app)",
            "openedOnly": True,
            "stationsTotal": len(serving),
            "stationsWithCoord": len(stations),
            "stationsFace": len(face_stations),
            "stationsEdgeOnly": len(edge_only),
            "stationsAny": len(out),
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
          f"edge-only {len(edge_only)}, any {len(out)}, "
          f"blank {len(serving) - len(out)}")
    print(f"dropped {dict(dropped)}")
    for probe in ("草桥", "永安里", "五道口", "东坝北", "管庄路西口"):
        gs = out.get(probe, [])
        print(probe, [(g["line"], g["kind"], len(g["coords"]))
                      for g in gs] or "blank")


if __name__ == "__main__":
    main()
