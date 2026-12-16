#!/usr/bin/env python3
"""Station elevation types （地上站/高架站/地下站） for all 48 cities
from OpenStreetMap, writing web/station-elevation.json.

Why: the app data had no above-ground attribute at all. OSM station
nodes in China almost never carry location=elevated/underground
(checked 2026-12-16: Chongqing extract had exactly one), so the
reliable signal is the infrastructure the station sits on:

  * the track way(s) containing the line's stop_position node in
    its route relation, tagged tunnel=yes / bridge=yes|viaduct /
    location=* / level=* / layer=*;
  * the relation's platform member nearest that stop, tagged
    location=* / level=* / layer=*;
  * the stop/station node itself when it does carry
    location/level/layer;
  * (2026-12-17) any classified track way containing the stop
    node, even when that way is not a member of the route
    relation (the other direction's track often is not);
  * (2026-12-17) classified platform / station-building ways
    near the station (spatial match, station-level evidence).
    A station building only ever claims elevated/underground
    from explicit location/level, never surface (an
    underground station's headhouse is level=0) and never
    from layer=* (a rendering stacking order — ground and
    underground station buildings routinely carry layer=1);
  * (2026-12-17) transition-track evidence: when classified
    track of BOTH kinds (above-ground and tunnel) passes near
    an otherwise unclassified station — the station sits in
    an untagged segment across a portal, e.g. Beijing Tuqiao
    (viaduct 238 m west, tunnel 467 m east) — the clearly
    nearer kind wins (medium). Both kinds must be present,
    so a ground terminus at the end of an elevated approach
    (only one kind nearby) is never inferred;
  * (2026-12-17) same-line neighbour inference: an unclassified
    non-terminus station whose immediate neighbours on the
    same line are both classified as the same type takes that
    type (medium confidence, iterated along an unclassified
    stretch bounded by the same type on both ends). Termini
    are never inferred from one neighbour — a ground terminus
    at the end of an elevated approach must not read elevated.
    A station with conflicting direct evidence is not inferred.

Classification is per (city, station, app line): a transfer station
can be elevated on one line and underground on another, and the
aggregate type then says "mixed" instead of pretending the whole
station is one thing. Evidence weights: platform 5, stop/station
node 4, station track way 3, adjacent-segment inference 1 (only
when the nearest classified track on BOTH sides of an unclassified
station segment agrees within 800 m; terminus single-side
inference is not used, it misreads ground termini). A short
(<250 m) classified station segment surrounded on both sides by
the opposite above/underground type is overridden by the sides
(building-passage / road-crossing piece, e.g. Chongqing Liziba). Conflicting strong evidence
for the same line (ratio < 3:1) leaves that line unclassified —
nothing is guessed. A station/line with no usable OSM evidence is
simply absent from the output; the report lists it as unknown.

Surface （地面） is only claimed from explicit evidence
(location=surface, level=0, tunnel=no+bridge=no, cutting/
embankment, layer=0 on a platform) — an untagged track way alone
is NOT treated as surface, because plenty of underground track in
OSM is untagged too.

Source: OpenStreetMap France province extracts
https://download.openstreetmap.fr/extracts/asia/china/<prov>.osm.pbf
(the same extracts web/gen_track_all.py uses; beijing/shanghai
re-downloaded 2026-12-16, md5-verified, the rest are the
2026-12-13 files in ~/workspace/osm-extracts).
Data (c) OpenStreetMap contributors, ODbL 1.0
(https://www.openstreetmap.org/copyright). Attribution lives in
the privacy policy + third-party list, not on the map
(user 2026-12-13, same rule as the track geometry).

Usage (needs pyosmium: pip install osmium):
  python3 web/gen_station_elevation.py <extract_dir>
Writes web/station-elevation.json + web/STATION-ELEVATION-NOTES.md
(coverage per city, unknown stations, method) and prints a summary.
Do not hand-edit the JSON; re-run after fresh extracts.

Output format (station-elevation.json):
  {"meta": {...source/method/coverage...},
   "cities": {"bj": {"西直门": {"t": "mixed",
                                "lines": {"13": "elevated",
                                          "2": "underground", ...},
                                "unknownLines": 0,
                                "conf": "high"}, ...}, ...}}
  t: elevated | surface | underground | mixed (above+underground)
     | surface_elevated (one line ground, another elevated)
  conf: high = explicit OSM tag on platform/stop/station track;
        medium = layer-only / adjacent-segment inference.
  Only classified stations appear. UI shows a tag only for
  elevated / surface / mixed / surface_elevated (underground is
  stored so "known underground" is distinguishable from "unknown"
  and mixed stations can be labelled honestly); when
  unknownLines > 0 at a transfer station the UI says 部分高架 /
  部分地上 instead of implying the whole station.
"""
import json
import math
import os
import sys
from collections import Counter, defaultdict

import osmium
from osmium.filter import TagFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# code -> (display name, routes folder, province extract)
CITIES = {
    "bj": ("北京", "web", "beijing"),
    "sy": ("沈阳", "web/shenyang", "liaoning"),
    "sh": ("上海", "web/shanghai", "shanghai"),
    "hb": ("哈尔滨", "web/harbin", "heilongjiang"),
    "dl": ("大连", "web/dalian", "liaoning"),
    "jh": ("金华", "web/jinhua", "zhejiang"),
    "cz": ("常州", "web/changzhou", "jiangsu"),
    "cq": ("重庆", "web/chongqing", "chongqing"),
    "cc": ("长春", "web/changchun", "jilin"),
    "sz": ("深圳", "web/shenzhen", "guangdong"),
    "cd": ("成都", "web/chengdu", "sichuan"),
    "qd": ("青岛", "web/qingdao", "shandong"),
    "sjz": ("石家庄", "web/shijiazhuang", "hebei"),
    "gz": ("广州", "web/guangzhou", "guangdong"),
    "nj": ("南京", "web/nanjing", "jiangsu"),
    "wh": ("武汉", "web/wuhan", "hubei"),
    "hz": ("杭州", "web/hangzhou", "zhejiang"),
    "zz": ("郑州", "web/zhengzhou", "henan"),
    "xa": ("西安", "web/xian", "shaanxi"),
    "su": ("苏州", "web/suzhou", "jiangsu"),
    "hf": ("合肥", "web/hefei", "anhui"),
    "jn": ("济南", "web/jinan", "shandong"),
    "cs": ("长沙", "web/changsha", "hunan"),
    "fz": ("福州", "web/fuzhou", "fujian"),
    "km": ("昆明", "web/kunming", "yunnan"),
    "nc": ("南昌", "web/nanchang", "jiangxi"),
    "ly": ("洛阳", "web/luoyang", "henan"),
    "dg": ("东莞", "web/dongguan", "guangdong"),
    "ty": ("太原", "web/taiyuan", "shanxi"),
    "nt": ("南通", "web/nantong", "jiangsu"),
    "lz": ("兰州", "web/lanzhou", "gansu"),
    "hhht": ("呼和浩特", "web/hohhot", "inner_mongolia"),
    "tz": ("台州", "web/taizhou", "zhejiang"),
    "hk": ("香港", "web/hongkong", "hong_kong"),
    "xz": ("徐州", "web/xuzhou", "jiangsu"),
    "xm": ("厦门", "web/xiamen", "fujian"),
    "wuhu": ("芜湖", "web/wuhu", "anhui"),
    "wz": ("温州", "web/wenzhou", "zhejiang"),
    "wlmq": ("乌鲁木齐", "web/urumqi", "xinjiang"),
    "sx": ("绍兴", "web/shaoxing", "zhejiang"),
    "nb": ("宁波", "web/ningbo", "zhejiang"),
    "nn": ("南宁", "web/nanning", "guangxi"),
    "gy": ("贵阳", "web/guiyang", "guizhou"),
    "fs": ("佛山", "web/foshan", "guangdong"),
    "chuzhou": ("滁州", "web/chuzhou", "anhui"),
    "mo": ("澳门", "web/macau", "macau"),
    "tj": ("天津", "web/tianjin", "tianjin"),
    "wx": ("无锡", "web/wuxi", "jiangsu"),
}

ROUTE_KINDS = ("subway", "light_rail", "tram", "monorail", "train")
TRACK_KINDS = ("subway", "light_rail", "tram", "monorail", "rail",
               "narrow_gauge", "funicular")


def hav(a, b):
    r = 6371000.0
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    dp = math.radians(b[0] - a[0])
    dl = math.radians(b[1] - a[1])
    h = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(h))


def norm_name(name):
    """Match key for an OSM or app station name."""
    if not name:
        return ""
    name = name.strip()
    # Bilingual names (HK/Macau: 「媽閣 Barra」) — keep the CJK head.
    if " " in name:
        head = name.split(" ", 1)[0]
        if any("\u4e00" <= ch <= "\u9fff" for ch in head):
            name = head
    # Drop parenthetical qualifiers: 木樨地（1号线） -> 木樨地
    for a, b in (("（", "）"), ("(", ")")):
        if a in name and name.endswith(b):
            name = name[:name.index(a)]
    name = name.replace(" ", "").replace("·", "").replace("-", "")
    # OSM often suffixes 站 where the app does not (and vice versa
    # for railway-station names); strip one trailing 站 both sides.
    if len(name) > 2 and name.endswith("站"):
        name = name[:-1]
    return name


def name_candidates(tags):
    out = []
    for k in ("name", "name:zh", "name:zh-Hans", "name:zh-Hant",
              "alt_name", "official_name", "short_name"):
        v = tags.get(k)
        if v:
            for part in v.split(";"):
                n = norm_name(part)
                if n and n not in out:
                    out.append(n)
    return out


def parse_level(v):
    if v is None:
        return None
    try:
        return float(str(v).split(";")[0].split("-")[0]
                     if not str(v).startswith("-")
                     else "-" + str(v)[1:].split(";")[0].split("-")[0])
    except ValueError:
        return None


def classify(tags, kind):
    """(type, strength) from OSM tags, or None.

    kind: 'platform' | 'stop' | 'station' | 'track'
    strength: 'strong' (explicit) | 'medium' (layer/inference-grade)
    """
    loc = tags.get("location")
    if loc == "elevated":
        return ("elevated", "strong")
    if loc == "underground":
        return ("underground", "strong")
    if loc in ("surface", "overground"):
        return ("surface", "strong")
    tunnel = tags.get("tunnel")
    bridge = tags.get("bridge")
    if tunnel in ("yes", "culvert"):
        return ("underground", "strong")
    if bridge and bridge != "no":
        return ("elevated", "strong")
    level = parse_level(tags.get("level"))
    if level is not None:
        if level >= 1:
            return ("elevated", "strong")
        if level <= -1:
            return ("underground", "strong")
        return ("surface", "strong")
    # tunnel=building_passage is deliberately NOT underground
    # evidence: it marks a through-building segment, which at a
    # station is usually an elevated/ground station box (e.g.
    # Chongqing Liziba, elevated through a residential block).
    if tunnel == "no" and bridge == "no":
        return ("surface", "medium")
    if tags.get("cutting") == "yes" or tags.get("embankment") == "yes":
        return ("surface", "medium")
    layer = parse_level(tags.get("layer"))
    if layer is not None:
        if layer >= 1:
            return ("elevated", "medium")
        if layer <= -1:
            return ("underground", "medium")
        if kind == "platform":
            return ("surface", "medium")
    return None


def classify_building(tags):
    """(type, strength) from a station building / station-area
    way, or None. Elevated/underground only: surface claims
    are deliberately not made from a building, because an
    underground station's headhouse sits at level=0/layer=0
    (and may even carry location=surface) while the platforms
    are below ground."""
    loc = tags.get("location")
    if loc == "elevated":
        return ("elevated", "strong")
    if loc == "underground":
        return ("underground", "strong")
    if tags.get("tunnel") in ("yes", "culvert"):
        return ("underground", "strong")
    level = parse_level(tags.get("level"))
    if level is not None and level != 0:
        return ("elevated" if level >= 1 else "underground",
                "strong")
    # layer=* on a station building is NOT evidence: it is a
    # rendering stacking order, and ground/underground station
    # buildings routinely carry layer=1/-1 (Beijing Anheqiaobei
    # ground station building layer=1, Hong Kong Olympic
    # underground station building layer=1, University surface
    # station building layer=-1 — all checked 2026-12-17).
    # Only explicit location/level/tunnel claims count here.
    return None


def dist_to_way_m(coord, coords):
    """Min distance (m) from coord to a way polyline."""
    pts = [c for c in coords if c]
    if not pts:
        return None
    if len(pts) == 1:
        return hav(coord, pts[0])
    # Local equirectangular projection around coord.
    kx = 111320.0 * math.cos(math.radians(coord[0]))
    ky = 110540.0
    px, py = coord[1] * kx, coord[0] * ky
    best = None
    for i in range(len(pts) - 1):
        ax, ay = pts[i][1] * kx, pts[i][0] * ky
        bx, by = pts[i + 1][1] * kx, pts[i + 1][0] * ky
        dx, dy = bx - ax, by - ay
        t = 0.0 if dx == dy == 0 else max(
            0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy)
                     / (dx * dx + dy * dy)))
        d = math.hypot(px - (ax + t * dx), py - (ay + t * dy))
        if best is None or d < best:
            best = d
    return best


class AppData:
    def __init__(self):
        self.stations = {}      # code -> set(station)
        self.lines = {}         # code -> {key: [station,...]}
        self.station_lines = {}  # (code, station) -> [line key]
        self.latlng = {}        # (code, station) -> (lat, lon)
        self.by_norm = defaultdict(list)  # norm name -> [(code, station)]
        for code, (_name, folder, _prov) in CITIES.items():
            with open(os.path.join(ROOT, folder, "routes.json"),
                      encoding="utf-8") as f:
                routes = json.load(f)
            self.lines[code] = {k: v.get("stations") or []
                                for k, v in routes["lines"].items()}
            sts = set()
            for key, seq in self.lines[code].items():
                for s in seq:
                    sts.add(s)
                    self.station_lines.setdefault((code, s), [])
                    if key not in self.station_lines[(code, s)]:
                        self.station_lines[(code, s)].append(key)
            self.stations[code] = sts
            for s in sts:
                self.by_norm[norm_name(s)].append((code, s))
            ll_path = os.path.join(ROOT, "web", "latlng",
                                   f"latlng-{code}.json")
            if os.path.exists(ll_path):
                with open(ll_path, encoding="utf-8") as f:
                    for s, coord in json.load(f).items():
                        if coord and len(coord) == 2:
                            self.latlng[(code, s)] = (coord[0], coord[1])

    def match_stop(self, tags, coord, prov):
        """[(code, station)] an OSM stop node plausibly is.

        Name must match; when the app has coordinates the stop must
        be within 1200 m (transfer complexes and big railway-station
        boxes stay well inside that). Without app coordinates
        (Macau, some Chongqing/Dalian stations) the city must belong
        to this extract's province (Hong Kong also appears in the
        Guangdong extract).
        """
        out = []
        for cand in name_candidates(tags):
            for code, station in self.by_norm.get(cand, []):
                if (code, station) in out:
                    continue
                ll = self.latlng.get((code, station))
                if ll and coord:
                    if hav(ll, coord) <= 1200:
                        out.append((code, station))
                elif CITIES[code][2] == prov or (code == "hk"
                                                 and prov == "guangdong"):
                    out.append((code, station))
        return out


def load_relations(path):
    rels = []
    fp = osmium.FileProcessor(path).with_filter(TagFilter(("type", "route")))
    for o in fp:
        if type(o).__name__ != "Relation":
            continue
        t = dict(o.tags)
        if t.get("route") not in ROUTE_KINDS:
            continue
        if t.get("state") in ("proposed", "abandoned", "disused") \
                or t.get("proposed") == "yes" or t.get("disused") == "yes":
            continue
        rels.append({"id": o.id, "tags": t,
                     "members": [(m.type, m.ref, m.role) for m in o.members]})
    return rels


NODE_FILTER = TagFilter(
    *[("railway", v) for v in
      ("station", "halt", "stop", "platform", "subway_entrance")],
    ("public_transport", "station"),
    ("public_transport", "stop_position"),
    ("public_transport", "platform"))
WAY_FILTER = TagFilter(
    *[("railway", v) for v in ("station", "halt", "platform",
                               "construction") + TRACK_KINDS],
    ("public_transport", "station"),
    ("public_transport", "platform"),
    ("building", "train_station"))


def load_nodes(path, want):
    """Member nodes, plus standalone station nodes carrying an
    explicit location/level (rare, but the most direct evidence
    there is) collected in the same pass."""
    nodes = {}
    station_nodes = []
    fp = osmium.FileProcessor(path).with_filter(NODE_FILTER)
    for o in fp:
        if type(o).__name__ != "Node":
            continue
        t = dict(o.tags)
        if o.id in want:
            nodes[o.id] = {"tags": t,
                           "coord": (o.location.lat, o.location.lon)}
        if (t.get("railway") in ("station", "halt")
                or t.get("public_transport") == "station") \
                and classify(t, "station") is not None:
            station_nodes.append(
                (o.id, t, (o.location.lat, o.location.lon)))
    return nodes, station_nodes


def load_ways(path, want):
    ways = {}
    fp = osmium.FileProcessor(path).with_filter(WAY_FILTER).with_locations()
    for o in fp:
        if type(o).__name__ == "Way" and o.id in want:
            coords = []
            refs = []
            for n in o.nodes:
                refs.append(n.ref)
                try:
                    coords.append((n.lat, n.lon))
                except Exception:
                    coords.append(None)
            ways[o.id] = {"tags": dict(o.tags), "refs": refs,
                          "coords": coords}
    return ways


TRACK_FILTER = TagFilter(
    *[("railway", v) for v in TRACK_KINDS])


def load_track_node_map(path):
    """node ref -> [(way id, classification)] for every
    classified passenger track way in the extract, member of
    a route relation or not. Refs + tags only (no geometry),
    so this pass is cheap; without a way length the
    classification is downgraded to medium, the same caution
    as for a merged multi-km relation way. Service tracks
    (yard/siding/crossover) are excluded: a depot lead
    containing a stop node says nothing about the platform."""
    out = defaultdict(list)
    fp = osmium.FileProcessor(path).with_filter(TRACK_FILTER)
    for o in fp:
        if type(o).__name__ != "Way":
            continue
        t = dict(o.tags)
        if t.get("service"):
            continue
        cls = classify(t, "track")
        if cls is None:
            continue
        if cls[1] == "strong":
            cls = (cls[0], "medium")
        for n in o.nodes:
            out[n.ref].append((o.id, cls))
    return out


SPATIAL_WAY_FILTER = TagFilter(
    ("building", "train_station"),
    ("railway", "station"), ("railway", "halt"),
    ("railway", "platform"),
    ("public_transport", "station"),
    ("public_transport", "platform"))
SPATIAL_NODE_FILTER = TagFilter(
    ("railway", "platform"), ("public_transport", "platform"))


def load_spatial_objects(path):
    """Classified platform / station-building objects for the
    spatial station-level match: [(obj_key, kind, cls, tags,
    coords)]. Bus infrastructure is excluded (a bus platform
    at level 0 next to an underground station is not a ground
    station)."""
    objs = []
    fp = osmium.FileProcessor(path).with_filter(
        SPATIAL_WAY_FILTER).with_locations()
    for o in fp:
        if type(o).__name__ != "Way":
            continue
        t = dict(o.tags)
        if t.get("bus") == "yes" or t.get("amenity") in ("bus_station", "taxi") \
                or t.get("taxi") == "yes" or t.get("highway") == "bus_stop":
            continue
        if t.get("railway") == "platform" \
                or t.get("public_transport") == "platform":
            kind, cls = "platform", classify(t, "platform")
        else:
            kind, cls = "station", classify_building(t)
        if cls is None:
            continue
        coords = []
        for n in o.nodes:
            try:
                coords.append((n.lat, n.lon))
            except Exception:
                coords.append(None)
        if any(coords):
            objs.append((("w", o.id), kind, cls, t, coords))
    fp = osmium.FileProcessor(path).with_filter(SPATIAL_NODE_FILTER)
    for o in fp:
        if type(o).__name__ != "Node":
            continue
        t = dict(o.tags)
        if t.get("bus") == "yes" or t.get("highway") == "bus_stop" \
                or t.get("amenity") == "taxi" or t.get("taxi") == "yes":
            continue
        cls = classify(t, "platform")
        if cls is not None:
            objs.append((("n", o.id), "platform", cls, t,
                         [(o.location.lat, o.location.lon)]))
    return objs


def load_classified_track_geoms(path):
    """[(way id, type, coords)] for classified passenger track
    ways, for the transition-track spatial match."""
    out = []
    fp = osmium.FileProcessor(path).with_filter(
        TRACK_FILTER).with_locations()
    for o in fp:
        if type(o).__name__ != "Way":
            continue
        t = dict(o.tags)
        if t.get("service"):
            continue
        cls = classify(t, "track")
        if cls is None:
            continue
        coords = []
        for n in o.nodes:
            try:
                coords.append((n.lat, n.lon))
            except Exception:
                coords.append(None)
        if any(coords):
            out.append((o.id, cls[0], coords))
    return out


def way_length(way):
    pts = [c for c in way["coords"] if c]
    return sum(hav(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def way_centroid(way):
    pts = [c for c in way["coords"] if c]
    if not pts:
        return None
    return (sum(p[0] for p in pts) / len(pts),
            sum(p[1] for p in pts) / len(pts))


# Evidence weights by object kind; strong evidence counts full,
# medium (layer-only etc.) half, adjacent inference is weight 1.
KIND_WEIGHT = {"platform": 5.0, "stop": 4.0, "station": 4.0, "track": 3.0}


def collect(extract_dir, app):
    """evidence[(code, station, line_key)][type] = weight, plus
    provenance counters. Line key may be None when the relation
    could not be mapped to an app line (evidence still counts
    toward the station aggregate, just not a named line)."""
    evidence = defaultdict(Counter)
    conf = defaultdict(set)      # (code, station, line) -> strengths
    seen = set()                 # dedupe same OSM object across
    # direction relations / overlapping extracts (HK in Guangdong)
    stats = Counter()

    def add(code, station, line, obj_key, cls, kind):
        if cls is None:
            return
        typ, strength = cls
        dedupe = (code, station, line, obj_key, typ)
        if dedupe in seen:
            return
        seen.add(dedupe)
        w = KIND_WEIGHT[kind] * (1.0 if strength == "strong" else 0.5)
        evidence[(code, station, line)][typ] += w
        conf[(code, station, line)].add(strength)
        stats[f"evidence:{kind}:{strength}:{typ}"] += 1

    provinces = sorted({prov for _n, _f, prov in CITIES.values()})
    for prov in provinces:
        path = os.path.join(extract_dir, f"{prov}.osm.pbf")
        if not os.path.exists(path):
            print(f"WARNING missing extract {path}", flush=True)
            stats[f"missing_extract:{prov}"] += 1
            continue
        rels = load_relations(path)
        # Stage 1: member nodes only, decide which relations are
        # really app lines before paying to load member ways with
        # geometry (national-rail relations carry thousands).
        want_nodes = {ref for r in rels for typ, ref, role in r["members"]
                      if typ == "n" and ("stop" in role
                                         or "platform" in role)}
        nodes, station_nodes = load_nodes(path, want_nodes)
        kept = []
        for rel in rels:
            stops = []
            for typ, ref, role in rel["members"]:
                if typ == "n" and "stop" in role and ref in nodes:
                    nd = nodes[ref]
                    matched = app.match_stop(nd["tags"], nd["coord"], prov)
                    stops.append((ref, matched, nd["coord"]))
            matched_stops = [s for s in stops if s[1]]
            if not stops:
                continue
            # Keep only relations that really are one of the app's
            # lines: most stops must match app stations. This drops
            # national-rail routes (route=train) whose few shared
            # names (南京南 etc.) would otherwise mislabel metro
            # stations, while keeping intercity metro lines that
            # OSM tags route=train.
            ratio = len(matched_stops) / len(stops)
            kind = rel["tags"].get("route")
            if kind in ("train", "tram"):
                # National-rail / tram routes sharing a few station
                # names with the metro must not leak in; a genuine
                # app line tagged train/tram matches most stops.
                keep = len(matched_stops) >= 5 and ratio >= 0.6
            else:
                keep = (len(matched_stops) >= 3 and ratio >= 0.4) \
                    or (len(matched_stops) >= 2 and ratio >= 0.5)
            if not keep:
                stats["relation_rejected"] += 1
                continue
            stats["relation_kept"] += 1
            kept.append((rel, matched_stops))
        # Stage 2: ways of kept relations only.
        want_ways = {ref for rel, _ms in kept
                     for typ, ref, _role in rel["members"] if typ == "w"}
        ways = load_ways(path, want_ways)
        print(f"{prov}: {len(rels)} route relations, {len(kept)} kept, "
              f"{len(nodes)} member nodes, {len(ways)} member ways",
              flush=True)

        # Standalone explicit station nodes.
        for oid, tags, coord in station_nodes:
            for code, station in app.match_stop(tags, coord, prov):
                add(code, station, None, ("n", oid),
                    classify(tags, "station"), "station")

        # Classified track ways by contained node (relation
        # member or not), used per matched stop below.
        track_node_map = load_track_node_map(path)

        # Spatial station-level evidence: classified platform /
        # station-building objects near a station (2026-12-17,
        # Beijing Tuqiao: building layer=1, own track segment
        # untagged across the portal). Line is None — this
        # evidence only decides a station no line classified,
        # so a neighbouring line's platform at a transfer
        # complex cannot override per-line evidence. Radius is
        # tight (platform 200 m / building 150 m to the object
        # geometry), wider (300 m) only when the object's name
        # matches the station.
        prov_stations = [(code, station, ll)
                         for (code, station), ll in app.latlng.items()
                         if CITIES[code][2] == prov
                         or (code == "hk" and prov == "guangdong")]
        grid = defaultdict(list)
        for code, station, ll in prov_stations:
            grid[(int(ll[0] * 100), int(ll[1] * 100))].append(
                (code, station, ll))
        for obj_key, kind, cls, otags, ocoords in \
                load_spatial_objects(path):
            pts = [c for c in ocoords if c]
            clat = sum(c[0] for c in pts) / len(pts)
            clon = sum(c[1] for c in pts) / len(pts)
            names = set(name_candidates(otags))
            base_radius = 200.0 if kind == "platform" else 150.0
            for gx in range(int(clat * 100) - 1, int(clat * 100) + 2):
                for gy in range(int(clon * 100) - 1,
                                int(clon * 100) + 2):
                    for code, station, ll in grid.get((gx, gy), []):
                        radius = 300.0 if norm_name(station) in names \
                            else base_radius
                        d = dist_to_way_m(ll, ocoords)
                        if d is not None and d <= radius:
                            add(code, station, None, obj_key, cls, kind)
                            stats[f"spatial:{kind}:{cls[0]}"] += 1

        # Transition-track evidence (2026-12-17): classified
        # track of both kinds near the station, clearly nearer
        # kind wins. See module docstring (Beijing Tuqiao).
        track_geoms = load_classified_track_geoms(path)
        tgrid = defaultdict(set)
        for ti, (_wid, _typ, tcoords) in enumerate(track_geoms):
            pts = [c for c in tcoords if c]
            for i in range(len(pts)):
                # Index vertices and ~500 m interpolations so a
                # long straight segment passing a station is
                # found from the station's grid cell.
                seg = [pts[i]]
                if i + 1 < len(pts):
                    d = hav(pts[i], pts[i + 1])
                    steps = int(d // 500)
                    for k in range(1, steps + 1):
                        f = k / (steps + 1)
                        seg.append((pts[i][0] + f * (pts[i + 1][0] - pts[i][0]),
                                    pts[i][1] + f * (pts[i + 1][1] - pts[i][1])))
                for c in seg:
                    tgrid[(int(c[0] * 100), int(c[1] * 100))].add(ti)
        for code, station, ll in prov_stations:
            cand = set()
            for gx in range(int(ll[0] * 100) - 1, int(ll[0] * 100) + 2):
                for gy in range(int(ll[1] * 100) - 1,
                                int(ll[1] * 100) + 2):
                    cand |= tgrid.get((gx, gy), set())
            nearest = {}  # "above"/"underground" -> (dist, type, wid)
            for ti in cand:
                wid, typ, tcoords = track_geoms[ti]
                d = dist_to_way_m(ll, tcoords)
                if d is None or d > 600:
                    continue
                group = "underground" if typ == "underground" else "above"
                if group not in nearest or d < nearest[group][0]:
                    nearest[group] = (d, typ, wid)
            if len(nearest) == 2:
                (da, ta, wa) = nearest["above"]
                (du, tu, wu) = nearest["underground"]
                if min(da, du) <= 350 and max(da, du) >= 1.4 * min(da, du):
                    typ, wid = (ta, wa) if da < du else (tu, wu)
                    add(code, station, None, ("w", wid),
                        (typ, "medium"), "station")
                    stats[f"transition:{typ}"] += 1

        node_to_ways = defaultdict(list)
        for wid, way in ways.items():
            if way["tags"].get("railway") in TRACK_KINDS:
                for ref in way["refs"]:
                    node_to_ways[ref].append(wid)

        for rel, matched_stops in kept:
            platforms = []   # (obj_key, tags, coords)
            rel_way_ids = []  # track ways in relation order
            rel_way_set = set()
            for typ, ref, role in rel["members"]:
                if "platform" in role:
                    if typ == "n" and ref in nodes:
                        nd = nodes[ref]
                        platforms.append((("n", ref), nd["tags"],
                                          [nd["coord"]]))
                    elif typ == "w" and ref in ways:
                        platforms.append((("w", ref), ways[ref]["tags"],
                                          ways[ref]["coords"]))
                elif typ == "w" and role in ("", "forward", "backward",
                                             "route"):
                    if ref in ways and \
                            ways[ref]["tags"].get("railway") in TRACK_KINDS:
                        rel_way_ids.append(ref)
                        rel_way_set.add(ref)

            # Map the relation to an app line per city by stop
            # overlap (a relation can span two app cities, e.g.
            # 广佛线 in gz+fs, 宁滁线 in nj+chuzhou).
            by_city = defaultdict(set)
            for _nid, matched, _c in matched_stops:
                for code, station in matched:
                    by_city[code].add(station)
            line_for_city = {}
            for code, sts in by_city.items():
                best, best_ov = None, 0
                for key, seq in app.lines[code].items():
                    ov = len(sts.intersection(seq))
                    if ov > best_ov:
                        best, best_ov = key, ov
                if best is not None and best_ov >= 2 and \
                        best_ov >= 0.5 * len(sts):
                    line_for_city[code] = best

            # Classified track ways in relation order, for the
            # adjacent-segment inference.
            way_cls = {}
            way_len = {}
            for wid in rel_way_ids:
                cls = classify(ways[wid]["tags"], "track")
                way_len[wid] = way_length(ways[wid])
                # A multi-km merged way (Beijing Line 1 is one
                # 28 km tunnel=yes way) describes the line in
                # general, not this station — its ground-level
                # terminus Pingguoyuan sits on it. Downgrade to
                # medium so confidence stays honest.
                if cls and cls[1] == "strong" and way_len[wid] > 2500:
                    cls = (cls[0], "medium")
                way_cls[wid] = cls

            for nid, matched, coord in matched_stops:
                nd = nodes[nid]
                # Track ways of this relation containing the stop.
                own_ways = [w for w in node_to_ways.get(nid, [])
                            if w in rel_way_set]
                own_cls = [way_cls[w] for w in own_ways if way_cls.get(w)]
                for code, station in matched:
                    line = line_for_city.get(code)
                    add(code, station, line, ("n", nid),
                        classify(nd["tags"], "stop"), "stop")
                    for wid in own_ways:
                        add(code, station, line, ("w", wid),
                            way_cls.get(wid), "track")
                    # Classified track ways containing this stop
                    # node but not in the relation (other
                    # direction / crossover-free second track).
                    for wid, cls in track_node_map.get(nid, []):
                        if wid not in rel_way_set:
                            add(code, station, line, ("w", wid),
                                cls, "track")
                    # Nearest platform member of this relation
                    # (min distance to the platform geometry —
                    # a long platform's centroid can sit >250 m
                    # from the stop while its edge is alongside).
                    best_plat, best_d = None, 250.0
                    for obj_key, ptags, pcoords in platforms:
                        if not pcoords or not coord:
                            continue
                        d = dist_to_way_m(coord, pcoords)
                        if d is not None and d < best_d:
                            best_d, best_plat = d, (obj_key, ptags)
                    if best_plat:
                        add(code, station, line, best_plat[0],
                            classify(best_plat[1], "platform"),
                            "platform")
                    # Adjacent-segment inference / override.
                    # Nearest classified track on both sides of
                    # the station segment (relation way order):
                    #  - station segment unclassified and both
                    #    sides agree within 800 m -> that type
                    #    (medium). Terminus single-side inference
                    #    is NOT used: ground termini at the end
                    #    of elevated approaches (Shanghai
                    #    Xinzhuang) would read as elevated.
                    #  - station segment is a short (<250 m)
                    #    classified piece surrounded on both
                    #    sides within 400 m by the opposite
                    #    above/underground type -> the sides win
                    #    (medium): a true underground station
                    #    between elevated segments needs portals
                    #    and ramps far longer than that, so a
                    #    short tunnel piece is a building passage
                    #    (Chongqing Liziba) and a short bridge
                    #    piece is a road crossing at a ground /
                    #    underground station throat.
                    if own_ways:
                        idxs = [i for i, w in enumerate(rel_way_ids)
                                if w in own_ways]
                        sides = []
                        for step in (-1, 1):
                            dist = 0.0
                            found = None
                            i = (min(idxs) if step < 0 else max(idxs)) + step
                            while 0 <= i < len(rel_way_ids) and dist <= 800:
                                w = rel_way_ids[i]
                                if way_cls.get(w):
                                    found = (way_cls[w][0], dist)
                                    break
                                dist += way_len[w]
                                i += step
                            sides.append(found)
                        inferred = None
                        if sides[0] and sides[1] and \
                                sides[0][0] == sides[1][0]:
                            if not own_cls:
                                inferred = sides[0][0]
                            else:
                                own_types = {c[0] for c in own_cls}
                                own_len = sum(way_len[w] for w in own_ways)
                                above = {"elevated", "surface"}
                                if own_len < 250 \
                                        and sides[0][1] <= 400 \
                                        and sides[1][1] <= 400 \
                                        and len(own_types) == 1 \
                                        and (list(own_types)[0] in above) \
                                        != (sides[0][0] in above):
                                    # Cancel the short segment's own
                                    # evidence by outweighing it.
                                    key = (code, station, line)
                                    dedupe = (code, station, line,
                                              ("surrounded", rel["id"]),
                                              sides[0][0])
                                    if dedupe not in seen:
                                        seen.add(dedupe)
                                        evidence[key][sides[0][0]] += 4.0
                                        conf[key].add("medium")
                                        stats["evidence:surrounded:"
                                              + sides[0][0]] += 1
                        if inferred:
                            key = (code, station, line)
                            dedupe = (code, station, line,
                                      ("adjacent", rel["id"]), inferred)
                            if dedupe not in seen:
                                seen.add(dedupe)
                                evidence[key][inferred] += 1.0
                                conf[key].add("medium")
                                stats[f"evidence:adjacent:{inferred}"] += 1
    return evidence, conf, stats


def resolve(counter):
    """Winning type for one (station, line) evidence counter."""
    if not counter:
        return None
    ranked = counter.most_common()
    top_type, top_w = ranked[0]
    if len(ranked) > 1:
        second_w = ranked[1][1]
        # Elevated vs surface are both above ground; a station
        # whose platform evidence says surface but whose approach
        # track is a bridge (or vice versa) is decided by weight,
        # no conflict veto. Above-vs-underground conflict needs a
        # clear winner, else leave unclassified.
        above = {"elevated", "surface"}
        if (top_type in above) != (ranked[1][0] in above) \
                and top_w < 3 * second_w:
            return None
    if top_w < 1.0:
        return None
    return top_type


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    extract_dir = sys.argv[1]
    app = AppData()
    evidence, conf, stats = collect(extract_dir, app)

    # First pass: per-(city, station, line) types from direct
    # evidence only.
    line_types_all = {}
    for code in CITIES:
        for station in app.stations[code]:
            lt = {}
            for line in app.station_lines.get((code, station), []):
                t = resolve(evidence.get((code, station, line),
                                         Counter()))
                if t:
                    lt[line] = t
            line_types_all[(code, station)] = lt

    # Same-line neighbour inference (2026-12-17): an
    # unclassified non-terminus station whose immediate
    # neighbours on the same line are both classified as the
    # same type takes that type, medium confidence. Iterated
    # to a fixpoint so an unclassified stretch bounded by the
    # same type on both ends fills in; a stretch bounded by
    # different types (a portal somewhere inside it, e.g.
    # Beijing Tuqiao's elevated/underground neighbours) fills
    # nothing. Termini are never inferred from a single
    # neighbour (ground-terminus protection), and a line with
    # conflicting direct evidence is left alone. Inferred
    # types are counted in stats as neighbour:<type>.
    changed = True
    while changed:
        changed = False
        for code in CITIES:
            for station in app.stations[code]:
                lt = line_types_all[(code, station)]
                for line in app.station_lines.get((code, station), []):
                    if line in lt:
                        continue
                    if evidence.get((code, station, line)):
                        continue  # conflicting/weak direct evidence
                    seq = app.lines[code][line]
                    if station not in seq:
                        continue
                    i = seq.index(station)
                    if i == 0 or i == len(seq) - 1:
                        continue  # terminus: single-side, no infer
                    a = line_types_all.get(
                        (code, seq[i - 1]), {}).get(line)
                    b = line_types_all.get(
                        (code, seq[i + 1]), {}).get(line)
                    if a and a == b:
                        lt[line] = a
                        conf[(code, station, line)].add("medium")
                        stats[f"neighbour:{a}"] += 1
                        changed = True

    # Per (city, station): line types + unmapped-relation evidence.
    cities_out = {}
    report = {}
    total = classified = above = 0
    for code in CITIES:
        stations_out = {}
        unknown = []
        type_counts = Counter()
        for station in sorted(app.stations[code]):
            total += 1
            line_types = dict(line_types_all.get((code, station), {}))
            strengths = set()
            for line in line_types:
                strengths |= conf.get((code, station, line), set())
            # Evidence from relations we could not map to a line:
            # only used when no line classified at all, so a stray
            # national-rail platform cannot override metro lines.
            if not line_types:
                key = (code, station, None)
                t = resolve(evidence.get(key, Counter()))
                if t:
                    line_types = {}
                    agg = t
                    strengths = conf.get(key, set())
                    unknown_lines = len(
                        app.station_lines.get((code, station), []))
                    stations_out[station] = {
                        "t": agg, "lines": {},
                        "unknownLines": unknown_lines,
                        "conf": "high" if "strong" in strengths
                        else "medium"}
                    type_counts[agg] += 1
                    classified += 1
                    if agg != "underground":
                        above += 1
                    continue
                unknown.append(station)
                continue
            types = set(line_types.values())
            if types == {"elevated"}:
                agg = "elevated"
            elif types == {"surface"}:
                agg = "surface"
            elif types == {"underground"}:
                agg = "underground"
            elif types == {"elevated", "surface"}:
                agg = "surface_elevated"
            else:
                agg = "mixed"
            unknown_lines = len(app.station_lines.get((code, station), [])) \
                - len(line_types)
            stations_out[station] = {
                "t": agg, "lines": line_types,
                "unknownLines": max(unknown_lines, 0),
                "conf": "high" if "strong" in strengths else "medium"}
            type_counts[agg] += 1
            classified += 1
            if agg != "underground":
                above += 1
        cities_out[code] = stations_out
        report[code] = {"total": len(app.stations[code]),
                        "classified": len(stations_out),
                        "types": dict(type_counts),
                        "unknown": unknown}
        print(f"{code} {CITIES[code][0]}: {len(stations_out)}/"
              f"{len(app.stations[code])} classified {dict(type_counts)}",
              flush=True)

    out = {
        "meta": {
            "source": "OpenStreetMap contributors (ODbL 1.0), "
                      "https://www.openstreetmap.org/copyright",
            "extract": "download.openstreetmap.fr province extracts; "
                       "beijing/shanghai 2026-12-16 (md5-verified), "
                       "other provinces 2026-12-13 files",
            "generator": "web/gen_station_elevation.py",
            "method": "per-line classification from OSM route-relation "
                      "stop_position track ways (tunnel/bridge/location/"
                      "level/layer), any classified track way containing "
                      "the stop node, nearest platform member, stop/"
                      "station node tags, and spatial platform/station-"
                      "building evidence; adjacent-segment and same-line "
                      "neighbour inference only when both sides agree "
                      "(termini never single-side); surface only from "
                      "explicit evidence; conflicts left unclassified",
            "coverage": {"cities": len(CITIES), "stationsTotal": total,
                         "stationsClassified": classified,
                         "aboveGroundOrMixed": above},
        },
        "cities": cities_out,
    }
    dst = os.path.join(ROOT, "web", "station-elevation.json")
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    print(f"wrote {dst} {os.path.getsize(dst)} bytes; "
          f"{classified}/{total} classified, {above} above/mixed")
    print("stats:", dict(stats))

    # Human-readable audit notes (not bundled in the app).
    lines = ["# 车站地上/高架/地下类型 — 数据说明与覆盖",
             "",
             "生成：`web/gen_station_elevation.py <extract_dir>`，"
             "输出 `web/station-elevation.json`（勿手改）。",
             "",
             "来源：OpenStreetMap（ODbL 1.0，© OpenStreetMap contributors），"
             "download.openstreetmap.fr 省份提取包；北京/上海 2026-12-16 "
             "下载并 md5 校验，其余为 2026-12-13 的本地提取包。"
             "署名在隐私政策/第三方清单，不上地图（与轨道几何同一口径）。",
             "",
             "方法：OSM 站节点几乎不带 location 标签（重庆提取包仅 1 个），"
             "故按线路 route relation 取 stop_position 节点所在的轨道 way "
             "标签（tunnel/bridge/location/level/layer）+ 关系内最近站台 "
             "member 标签 + stop/车站节点标签，逐（城市，车站，线路）判定；"
             "换乘站各线不同则聚合为 mixed（部分地上/高架）。"
             "2026-12-17 补三类证据：含 stop 节点的已分类轨道 way（不限关系"
             "成员，对向轨道常不在关系内）；车站附近已分类站台/站房建筑"
             "（空间匹配，站台 200m/站房 150m、名称相符 300m，只作站级"
             "证据、站房只认显式 location/level 不判地面也不认 layer"
             "（layer 是渲染层序，地面/地下站房常带 layer=1，2026-12-17"
             "核安河桥北/香港奥运/大学站后剔除）；"
             "过渡段轨道证据（站旁 600m 内地上与隧道轨道都有、较近一侧"
             "在 350m 内且距离比 ≥1.4 才判该类，北京土桥高架桥 238m/"
             "隧道 467m 即靠此补上；只有一类轨道的地面终点站不推断）；"
             "同线邻站推断（非终点站两侧邻站同线同类型才推断，迭代填充"
             "两端同类的未分类区段，终点站单侧不推断，有冲突证据不推断）。"
             "站段本身无标签时，仅当两侧最近已分类轨道在 800m 内一致"
             "才推断（终点站单侧不推断，防地面终点站误读高架），置信度 medium；"
             "短站段（<250m）被两侧异类轨道包围时以两侧为准"
             "（穿楼/跨路短段，置信度 medium）；"
             "地面站只认显式证据（location=surface、level=0、"
             "tunnel=no+bridge=no、cutting/embankment、站台 layer=0），"
             "无标签轨道不默认地面。强证据冲突（地上 vs 地下且权重比 <3:1）"
             "的线路不分类。无可靠证据的车站不在 JSON 中出现，下表列为未知，"
             "不编造。",
             "",
             "已知局限（OSM 标签口径，非官方敷设方式）：地面站显式证据很少，"
             "故地面站检出率低——位于高架/隧道标签区段上的地面站会读作"
             "高架/地下（如北京四惠、苹果园1号线、东直门13号线、上海莘庄、"
             "南京小行在 OSM 中均为隧道/桥梁区段标签）；"
             "tunnel=building_passage 不作地下证据（重庆李子坝为穿楼高架）；"
             "超 2.5km 的合并长 way 标签只作 medium 置信。"
             "标签用于提示地上/高架，不作官方定性。",
             "",
             f"总覆盖：{classified}/{total} 站已分类（48 城），"
             f"其中地上/高架/混合 {above} 站。",
             "",
             "| 城市 | 已分类/总站 | 高架 | 地面 | 地面+高架 | 混合（地上+地下） | 地下 | 未知 |",
             "|---|---|---|---|---|---|---|---|"]
    for code in CITIES:
        r = report[code]
        t = r["types"]
        lines.append(
            f"| {CITIES[code][0]} ({code}) | {r['classified']}/{r['total']} "
            f"| {t.get('elevated', 0)} | {t.get('surface', 0)} "
            f"| {t.get('surface_elevated', 0)} | {t.get('mixed', 0)} "
            f"| {t.get('underground', 0)} | {len(r['unknown'])} |")
    lines += ["", "## 未知车站（无可靠 OSM 证据，未标注）", ""]
    for code in CITIES:
        u = report[code]["unknown"]
        lines.append(f"- {CITIES[code][0]} ({code}) {len(u)} 站："
                     + ("、".join(u) if u else "无"))
    notes = os.path.join(ROOT, "web", "STATION-ELEVATION-NOTES.md")
    with open(notes, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"wrote {notes}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
