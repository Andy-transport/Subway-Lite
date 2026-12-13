#!/usr/bin/env python3
"""B01-B05 regression: mirror of the unified service-state logic
(TransferLabels.swift segDirCandidates/segService + template.html
mirror) run against the bundled routes/timetable data.

Covers: loop direction by actual travel (incl. wrap edge and the
per-line array-orientation table), Shanghai branch mapping,
unknown tri-state, service-group sorting with waiting counted,
and per-segment before-first/after-last reasons.
Run: python3 web/regression_b01_b05.py  (exit 1 on any failure)
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CITIES = {
    "bj": "web", "sh": "web/shanghai", "cd": "web/chengdu",
    "cq": "web/chongqing", "gz": "web/guangzhou", "hb": "web/harbin",
    "wh": "web/wuhan", "xa": "web/xian", "zz": "web/zhengzhou",
    "wx": "web/wuxi", "qd": "web/qingdao", "mo": "web/macau",
}
# Same tables as TransferLabels.swift / template.html.
RING_FORWARD_INNER = {
    "bj": {"2": False, "10": True}, "sh": {"4": True},
    "cd": {"7": False}, "cq": {"0": True}, "gz": {"11": False},
    "hb": {"3": True}, "wh": {"12": True}, "xa": {"8": False},
    "zz": {"5": True},
}
BRANCH = {
    "5B": ("5", "闵行开发区", "莘庄"),
    "10B": ("10", "基隆路", "航中路"),
    "11B": ("11", "迪士尼", "花桥"),
}

DATA = {}
for code, folder in CITIES.items():
    DATA[code] = (
        json.load(open(os.path.join(ROOT, folder, "routes.json"))),
        json.load(open(os.path.join(ROOT, "web/timetable", code + ".json"))),
    )

FAIL = []
PASS = [0]


def check(name, cond, detail=""):
    if cond:
        PASS[0] += 1
    else:
        FAIL.append(f"{name} {detail}")


def to_min(s):
    if not s:
        return None
    h, m = s.split(":")
    return int(h) * 60 + int(m)


def is_loop(city, line):
    routes, _ = DATA[city]
    info = routes["lines"].get(line)
    if not info or len(info["stations"]) < 3:
        return False
    if info.get("loop"):
        return True
    first, last = info["stations"][0], info["stations"][-1]
    return any(
        e[2] == line and {e[0], e[1]} == {first, last}
        for e in routes["edges"]
    )


def seg_ring(city, line, frm, to, stops=0):
    routes, _ = DATA[city]
    sts = routes["lines"][line]["stations"]
    n = len(sts)
    fi, ti = sts.index(frm), sts.index(to)
    fwd_inner = RING_FORWARD_INNER[city][line]

    def ring(forward):
        return "内环" if forward == fwd_inner else "外环"

    if stops > 0:
        fwd_hit = (fi + stops) % n == ti
        bwd_hit = (fi - stops) % n == ti
        if fwd_hit and bwd_hit:
            return None
        if fwd_hit:
            return ring(True)
        if bwd_hit:
            return ring(False)
    fwd, bwd = (ti - fi) % n, (fi - ti) % n
    if fwd == bwd:
        return None
    return ring(fwd < bwd)


def candidates(city, line, frm, to, stops=0):
    routes, tt = DATA[city]
    sts = routes["lines"][line]["stations"]
    if city == "sh" and line in BRANCH:
        tt_key, fwd_dir, bwd_dir = BRANCH[line]
        fi = sts.index(frm) if frm in sts else -1
        ti = sts.index(to) if to in sts else -1
        if fi >= 0 and ti >= 0 and fi != ti:
            forward = ti > fi
        elif fi >= 0:
            forward = True if fi == len(sts) - 1 else (False if fi == 0 else None)
        elif ti >= 0:
            forward = True if ti == 0 else (False if ti == len(sts) - 1 else None)
        else:
            forward = None
        if forward is None:
            return []
        direction = fwd_dir if forward else bwd_dir
        return [d for d in tt.get(frm, {}).get(tt_key, [])
                if d["dir"] == direction and (d["first"] or d["last"])]
    if is_loop(city, line):
        ring = seg_ring(city, line, frm, to, stops)
        if not ring:
            return []
        return [d for d in tt.get(frm, {}).get(line, [])
                if d["dir"] == ring and (d["first"] or d["last"])]
    fi, ti = sts.index(frm), sts.index(to)
    dirs = tt.get(frm, {}).get(line, [])
    same = [d for d in dirs
            if (d["first"] or d["last"]) and d["dir"] in sts
            and (sts.index(d["dir"]) > fi if ti > fi else sts.index(d["dir"]) < fi)]
    if same:
        return same
    external = [d for d in dirs
                if (d["first"] or d["last"]) and d["dir"] != frm
                and d["dir"] not in sts]
    return external if len(external) == 1 else []


def service(city, line, frm, to, clock_min, stops=0):
    """(state, next_clock, dir) at a clock minute (04:00 rule)."""
    at = clock_min + 1440 if clock_min < 240 else clock_min
    windows = []
    for d in candidates(city, line, frm, to, stops):
        f0, l0 = to_min(d["first"]), to_min(d["last"])
        if f0 is None or l0 is None:
            continue
        svc = lambda m: m + 1440 if m < 240 else m  # noqa: E731
        f, l = svc(f0), svc(l0)
        if l < f:
            l += 1440
        windows.append((f, l, d["dir"]))
    if not windows:
        return ("unknown", None, None)
    first = min(w[0] for w in windows)
    direction = windows[0][2]
    if any(f <= at <= l for f, l, _ in windows):
        return ("rideable", None, direction)
    future = [f for f, _, _ in windows if f > at]
    if future:
        return ("beforeFirst", min(future) % 1440, direction)
    if clock_min < first % 1440:
        return ("beforeFirst", first % 1440, direction)
    return ("afterLast", first % 1440, direction)


# --- Orientation table is read off the data: 内环 first/last
# times increase station-by-station in the travel direction.
for city, lines in RING_FORWARD_INNER.items():
    routes, tt = DATA[city]
    for line, fwd_inner in lines.items():
        sts = routes["lines"][line]["stations"]
        n = len(sts)
        for field in ("first", "last"):
            vals = []
            for st in sts:
                rows = [d for d in tt.get(st, {}).get(line, []) if d["dir"] == "内环"]
                v = to_min(rows[0][field]) if rows else None
                vals.append(v + 1440 if v is not None and v < 240 else v)
            step = 1 if fwd_inner else -1
            good = sum(
                1 for i in range(n)
                if vals[i] is not None and vals[(i + step) % n] is not None
                and 0 < vals[(i + step) % n] - vals[i] <= 15
            )
            bad = sum(
                1 for i in range(n)
                if vals[i] is not None and vals[(i - step) % n] is not None
                and 0 < vals[(i - step) % n] - vals[i] <= 15
            )
            # Last-train progression is decisive everywhere;
            # first-train progression is flat/synthetic on a
            # few loops (cq/wh), so it only has to favour the
            # table direction over the opposite one.
            ok = good >= n - 3 if field == "last" else good > bad
            check(f"orientation {city}/{line} {field}", ok,
                  f"good={good} bad={bad}/{n}")

# --- B01: Beijing loops at 03:00 / normal / 23:59, both rings.
cases = [
    # 安定门->雍和宫 is 内环 (against array order), first 05:09.
    ("bj", "2", "安定门", "雍和宫", 180, "beforeFirst", "05:09", "内环"),
    ("bj", "2", "安定门", "鼓楼大街", 180, "beforeFirst", "05:29", "外环"),
    ("bj", "2", "安定门", "雍和宫", 480, "rideable", None, "内环"),
    ("bj", "2", "安定门", "雍和宫", 1439, "afterLast", "05:09", "内环"),
    ("bj", "10", "国贸", "双井", 180, "beforeFirst", "05:34", "内环"),
    ("bj", "10", "双井", "国贸", 180, "beforeFirst", "05:37", "外环"),
    ("bj", "10", "国贸", "双井", 480, "rideable", None, "内环"),
    # Wrap edge: 积水潭->西直门 (array seam) is 外环 for Line 2.
    ("bj", "2", "积水潭", "西直门", 180, "beforeFirst", None, "外环"),
    ("bj", "2", "西直门", "积水潭", 180, "beforeFirst", None, "内环"),
    # Normal line control.
    ("bj", "1", "西单", "复兴门", 180, "beforeFirst", None, None),
    ("bj", "1", "西单", "复兴门", 480, "rideable", None, None),
]
for city, line, frm, to, clock, want, want_next, want_dir in cases:
    state, nxt, direction = service(city, line, frm, to, clock, stops=1)
    nxt_s = f"{nxt // 60:02d}:{nxt % 60:02d}" if nxt is not None else None
    check(f"B01 {city}/{line} {frm}->{to} @{clock}",
          state == want and (want_next is None or nxt_s == want_next)
          and (want_dir is None or direction == want_dir),
          f"got {state} {nxt_s} {direction}")

# Every loop direction entry in every loop city: 03:00 must
# never read rideable (the 762-misjudgement class).
loop_entries = 0
for city, lines in RING_FORWARD_INNER.items():
    routes, tt = DATA[city]
    for line, fwd_inner in lines.items():
        sts = routes["lines"][line]["stations"]
        n = len(sts)
        for i, st in enumerate(sts):
            for ring in ("内环", "外环"):
                forward = (ring == "内环") == fwd_inner
                nxt_st = sts[(i + 1) % n] if forward else sts[(i - 1) % n]
                state, _, direction = service(city, line, st, nxt_st, 180, stops=1)
                loop_entries += 1
                check(f"B01 loop03 {city}/{line} {st} {ring}",
                      state != "rideable" and direction == ring,
                      f"got {state} {direction}")
print(f"loop direction entries checked at 03:00: {loop_entries}")

# Multi-city 03:00 sampling (non-loop + unknown cities).
sample = [
    ("sh", "4", "宜山路", "虹桥路", "beforeFirst"),
    ("cd", "7", "火车北站", "驷马桥", "beforeFirst"),
    ("cq", "0", "重庆西站", "上桥", "beforeFirst"),
    ("gz", "11", "赤沙", "龙潭", "beforeFirst"),
    ("hb", "3", "太平桥", "靖宇公园", "beforeFirst"),
    ("wh", "12", "汉口站北广场", "石桥", "beforeFirst"),
    ("xa", "8", "山门口", "省体育馆", "beforeFirst"),
    ("zz", "5", "月季公园", "五一公园", "beforeFirst"),
]
for city, line, frm, to, want in sample:
    state, _, _ = service(city, line, frm, to, 180, stops=1)
    check(f"B01 sample {city}/{line}", state == want, f"got {state}")

# --- B02: Shanghai branches hit main-line timetable directions.
branch_cases = [
    ("11B", "花桥", "光明路", 180, "beforeFirst", "05:37", "迪士尼"),
    ("11B", "花桥", "光明路", 480, "rideable", None, "迪士尼"),
    ("11B", "光明路", "花桥", 360, "beforeFirst", "06:58", "花桥"),
    ("5B", "金平路", "华宁路", 360, "beforeFirst", "06:19", "闵行开发区"),
    ("5B", "华宁路", "金平路", 330, "beforeFirst", "05:54", "莘庄"),
    ("10B", "航中路", "紫藤路", 180, "beforeFirst", "05:30", "基隆路"),
    ("10B", "紫藤路", "航中路", 360, "beforeFirst", "06:23", "航中路"),
    ("10B", "龙柏新村", "龙溪路", 480, "rideable", None, "基隆路"),
    ("10B", "龙溪路", "龙柏新村", 480, "rideable", None, "航中路"),
]
for line, frm, to, clock, want, want_next, want_dir in branch_cases:
    state, nxt, direction = service("sh", line, frm, to, clock, stops=1)
    nxt_s = f"{nxt // 60:02d}:{nxt % 60:02d}" if nxt is not None else None
    check(f"B02 sh/{line} {frm}->{to}",
          state == want and direction == want_dir
          and (want_next is None or nxt_s == want_next),
          f"got {state} {nxt_s} {direction}")

# --- B03: no timetable entry -> unknown, never rideable.
for city, line, frm, to in [
    ("wx", "S1", "江阴外滩", "中山公园"),
    ("qd", "6", "华山", "星海滩路"),
    ("mo", "ML", "海洋", "馬會"),
]:
    routes, _ = DATA[city]
    if line not in routes["lines"]:
        # Resolve the line actually serving the station.
        line = next(k for k, v in routes["lines"].items() if frm in v["stations"])
    state, nxt, _ = service(city, line, frm, to, 180, stops=1)
    check(f"B03 {city}/{line} {frm}", state == "unknown" and nxt is None,
          f"got {state} {nxt}")

# --- B04/B05: Beijing South -> Guomao at 05:10 segments.
# 14号线 first 05:27 (beforeFirst, wait 17), 4号线 rideable,
# 菜市口 7号线往环球度假区 first 05:39 (beforeFirst, not
# 已过末班 23:09), evening same segment afterLast.
state, nxt, direction = service("bj", "14", "北京南站", "蒲黄榆", 310, stops=3)
check("B04 bj/14 北京南站 05:10", state == "beforeFirst" and nxt == 327,
      f"got {state} {nxt}")
state, _, _ = service("bj", "4", "北京南站", "菜市口", 310, stops=2)
check("B04 bj/4 北京南站 05:10", state == "rideable", f"got {state}")
state, nxt, direction = service("bj", "7", "菜市口", "虎坊桥", 320, stops=1)
check("B05 bj/7 菜市口 05:20", state == "beforeFirst" and nxt == 339
      and direction == "环球度假区", f"got {state} {nxt} {direction}")
state, nxt, _ = service("bj", "7", "菜市口", "虎坊桥", 1439, stops=1)
check("B05 bj/7 菜市口 23:59", state == "afterLast" and nxt == 339,
      f"got {state} {nxt}")

# Sorting/badge simulation: service group first, waiting in
# effective minutes; 早 badge only in the rideable group.
routes_sim = [
    {"name": "14->10 wait", "rank": 1, "eff": 17 + 23},
    {"name": "4->1 rideable", "rank": 0, "eff": 27},
    {"name": "unknown", "rank": 2, "eff": 20},
    {"name": "afterLast", "rank": 3, "eff": 18},
]
ordered = sorted(routes_sim, key=lambda r: (r["rank"], r["eff"]))
check("B04 sort", [r["name"] for r in ordered] ==
      ["4->1 rideable", "14->10 wait", "unknown", "afterLast"])
min_eff = min(r["eff"] for r in routes_sim if r["rank"] == 0)
badged = [r["name"] for r in routes_sim if r["rank"] == 0 and r["eff"] == min_eff]
check("B04 badge", badged == ["4->1 rideable"])

# Swift/JS tables must carry the same orientation/branch data.
swift = open(os.path.join(ROOT, "app/TransferLabels.swift")).read()
js = open(os.path.join(ROOT, "web/template.html")).read()
for token in ('"2": false', '"10": true', '"11B"', "迪士尼", "闵行开发区",
              "segService", "routeServiceRank", "时刻待确认"):
    check(f"swift token {token}", token in swift)
for token in ("'2': false", "'10': true", "'11B'", "segService",
              "routeServiceRank", "时刻待确认"):
    check(f"js token {token}", token in js)
# No first-row fallback remains in either resolver.
check("swift no first-row fallback", "rows.first" not in swift)
check("js no first-row fallback", "rows[0].first" not in js)

print(f"passed {PASS[0]}, failed {len(FAIL)}")
for f in FAIL[:40]:
    print("FAIL", f)
sys.exit(1 if FAIL else 0)
