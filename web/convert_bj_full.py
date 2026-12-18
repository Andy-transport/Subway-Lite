#!/usr/bin/env python3
"""Convert the Beijing full-timetable harvest into the compact
format the app bundles.

Inputs (~/workspace/bj-timetable-harvest/):
  bj-full-timetable.json  station -> line -> direction -> day type
                          -> {hours: {h: [minutes]}, shortRoute}
  station-info.json       loc -> {stationName, exits, facilitys}
  all_stations.json       loc -> station name

Outputs (this repo):
  web/timetable/bj-full.json
      {station: {lineKey: {appDir: {"w": [min...], "e": [min...],
                                     "sw": [min...], "se": [min...],
                                     "tw": {"min": terminus},
                                     "te": {"min": terminus},
                                     "lg": [{"c": "#RRGGBB",
                                             "t": terminus}]}}}}
      w/e = weekday/weekend departures as minutes since 00:00
      (AP exception: 首都机场线 posters are 周五 vs
      周一至周四+双休日, stored w=周五 / e=周一至周四+双休日;
      B63 NOTES-bj.md)
      (0..1439; after-midnight trains keep their small minute and
      the app's service-day logic rolls them past 1440),
      sw/se = the subset flagged shortRoute （区间车）,
      tw/te = short-route terminus per minute (from the source
      images' colour legend, harvested 2026-12-01; where the
      legend + disc colour were read confidently, plus — since
      2026-12-02 — every short minute of a day whose legend
      names exactly one terminus, which the legend itself
      proves),
      lg = the direction's colour legend for display.
      Directions are the APP's timetable direction names
      (web/timetable/bj.json), paired geometrically:
        - loop lines (2/10): the harvest direction is the next
          station; 内环 = next in station order, 外环 = previous
          (same rule as TransferLabels.loopRing);
        - other lines: pair by which side of the station the
          direction's terminal/next station sits on;
        - name aliases （首都机场 -> 2号航站楼， truncated names
          like 北京西 / 亦庄火车） resolved by containment.
      Day types: 工作日/工作日1 -> w, 双休日 -> e,
      工作日双休日中线 -> both, AP's 无后缀/周五 -> e/w.
      Unpaired directions are reported, never guessed.
  web/station-info/bj.json
      {station: {"exits": [...], "facilities": [...]}} in the
      string-list shape RealMapView already reads.

App first/last data (web/timetable/bj.json) is NOT modified:
the full table only feeds next-train / full-day displays.

WARNING (B63, 防覆盖): bj-full.json on disk carries many
hand-fixed fields this generator does not produce
(lgw/lge/olw/ole, ow/oe/ol, xw/xe/xl, dw/dl, plus hand
minute/legend corrections from B60/B62/B63 audits).
Re-running this script would silently drop all of them,
so main() refuses to overwrite an existing bj-full.json
that contains such fields. Only pass
--force-overwrite-bj-full after a full audit plan that
re-applies every hand fix; merging fields back was
rejected as unsafe (it would also resurrect deliberately
deleted slots, e.g. T1/XJ estimates, and still lose hand
minute corrections).
"""
import json
import os
import sys

HARVEST = os.path.expanduser("~/workspace/bj-timetable-harvest")
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def minutes_of(day):
    out, short = set(), set()
    for h, ms in (day.get("hours") or {}).items():
        for m in ms:
            out.add(int(h) * 60 + int(m))
    for h, ms in (day.get("shortRoute") or {}).items():
        for m in ms:
            short.add(int(h) * 60 + int(m))
    # Geometrically verified disc minutes (colors harvest):
    # union into the short set — the original parse missed some
    # pastel-disc minutes in shortRoute.
    for h, ms in (day.get("discMinutes") or {}).items():
        for m in ms:
            short.add(int(h) * 60 + int(m))
    terminus = {}
    for h, mm in (day.get("shortTerminus") or {}).items():
        for m, t in mm.items():
            terminus[int(h) * 60 + int(m)] = t
    terminus = {m: t for m, t in terminus.items() if m in out}
    short &= out
    # Single-terminus legend fill (2026-12-02): the poster legend
    # enumerates every short-route terminus used in that day's
    # table. When this day's legend names exactly one terminus
    # and no already-tagged minute disagrees, every short minute
    # in the table necessarily terminates there — tag the ones
    # the colour harvest left untagged (they rendered as grey
    # circles under a coloured legend). Multi-terminus legends
    # and unread legends stay untagged (grey fallback).
    legend_terms = {lg.get("terminus") for lg in (day.get("legend") or [])}
    legend_terms.discard("")
    legend_terms.discard(None)
    # 始发空车 (red hollow circle, empty-origin trains) is not a
    # terminus: it must not count toward the single-terminus fill,
    # nor block it via terminus.values().
    legend_terms.discard("始发空车")
    term_vals = set(terminus.values()) - {"始发空车"}
    if len(legend_terms) == 1 and term_vals <= legend_terms:
        only = next(iter(legend_terms))
        for m in short:
            terminus.setdefault(m, only)
    return out, short, terminus


def svc_min(m):
    """Service-day minute: after-midnight (<04:00) rolls past 1440."""
    return m + 1440 if m < 240 else m


def fmt(m):
    return "%02d:%02d" % ((m % 1440) // 60, m % 60)


def to_min(t):
    if not t:
        return None
    h, m = t.split(":")
    return int(h) * 60 + int(m)


def pair_direction(station, line_key, full_dir, app_dirs, line):
    """Return the app direction name for one harvest direction.

    The same app direction may be returned for several harvest
    directions (e.g. 郭公庄 and the through-running
    郭公庄站、阎村东 tables, or an OCR variant like 国家图书语） —
    the caller merges their minutes.
    """
    names = [d["dir"] for d in app_dirs
             if d.get("first") is not None or d.get("last") is not None]
    if full_dir in names:
        return full_dir
    sts = line.get("stations") or []
    if station not in sts:
        return None
    i = sts.index(station)
    if line.get("loop"):
        # Ring direction depends on station-list order: routes.json
        # lists Line 2 counter-clockwise (next station = outer ring)
        # and Line 10 clockwise (next = inner ring). Mirrors the
        # app's TransferLabels.ringForwardIsInner (bj 2=false, 10=true).
        # Assuming next=inner for both swapped Line 2 in bj-full
        # (found 2026-12-17 audit).
        n = len(sts)
        fwd = "外环" if line_key == "2" else "内环"
        back = "内环" if line_key == "2" else "外环"
        if full_dir == sts[(i + 1) % n]:
            return fwd
        if full_dir == sts[(i - 1 + n) % n]:
            return back
        return None
    # Non-loop: try each 、-separated part as a station on the line.
    for part in full_dir.replace("站、", "、").split("、"):
        part = part.strip()
        cands = [part, part + "站"] if not part.endswith("站") else [part]
        for c in cands:
            if c in sts and c != station:
                side = 1 if sts.index(c) > i else -1
                hits = [nm for nm in names
                        if nm in sts and nm != station
                        and (1 if sts.index(nm) > i else -1) == side]
                if len(hits) == 1:
                    return hits[0]
                if not hits:
                    # App terminal beyond the routes station list
                    # (e.g. 房山线 燕山， past 阎村东）: the one app
                    # direction whose terminal is not in the list.
                    off = [nm for nm in names if nm not in sts]
                    if len(off) == 1:
                        return off[0]
    # Aliases / truncated names by containment.
    alias = {"首都机场": "2号航站楼"}
    if full_dir in alias and alias[full_dir] in names:
        return alias[full_dir]
    hits = [nm for nm in names
            if nm.startswith(full_dir) or full_dir.startswith(nm)]
    if len(hits) == 1:
        return hits[0]
    # OCR near-miss (e.g. 国家图书语 for 国家图书馆）: unique
    # high-similarity app direction.
    import difflib
    scored = sorted(((difflib.SequenceMatcher(None, full_dir, nm).ratio(), nm)
                     for nm in names), reverse=True)
    if scored and scored[0][0] >= 0.75 and (len(scored) == 1 or scored[1][0] < scored[0][0]):
        return scored[0][1]
    return None


def derived_direction(station, full_dir, line, line_key=None):
    """App-style direction name when the app has no timetable
    entry for this station+line at all (full-only data)."""
    sts = line.get("stations") or []
    if station not in sts:
        return None
    i = sts.index(station)
    if line.get("loop"):
        n = len(sts)
        fwd = "外环" if line_key == "2" else "内环"
        back = "内环" if line_key == "2" else "外环"
        if full_dir == sts[(i + 1) % n]:
            return fwd
        if full_dir == sts[(i - 1 + n) % n]:
            return back
        return None
    if full_dir in sts and full_dir != station:
        return sts[-1] if sts.index(full_dir) > i else sts[0]
    return full_dir


HAND_FIXED_FIELDS = {"lgw", "lge", "olw", "ole", "ow", "oe", "ol",
                     "xw", "xe", "xl", "dw", "dl"}


def guard_no_overwrite():
    dst = os.path.join(REPO, "web/timetable/bj-full.json")
    if "--force-overwrite-bj-full" in sys.argv or not os.path.exists(dst):
        return
    try:
        existing = load(dst)
    except Exception:
        return
    found = sorted({k for lines in existing.values()
                    for dirs in lines.values()
                    for entry in dirs.values()
                    for k in entry if k in HAND_FIXED_FIELDS})
    if found:
        print("REFUSING to overwrite %s: it contains hand-fixed "
              "fields %s that this generator does not produce "
              "(B60/B62/B63 audits). Re-running would drop them. "
              "Pass --force-overwrite-bj-full only with a plan "
              "to re-apply every hand fix." % (dst, ",".join(found)),
              file=sys.stderr)
        sys.exit(2)


def main():
    guard_no_overwrite()
    full = load(os.path.join(HARVEST, "bj-full-timetable.json"))["stations"]
    app = load(os.path.join(REPO, "web/timetable/bj.json"))
    routes = load(os.path.join(REPO, "web/routes.json"))["lines"]

    out = {}
    unmatched, big_diffs, full_only = [], [], []
    paired = 0
    for station, lines in full.items():
        for raw_key, dirs in lines.items():
            key = "1" if raw_key == "八通线" else raw_key
            line = routes.get(key) or {}
            app_dirs = (app.get(station) or {}).get(key) or []
            app_names = [d["dir"] for d in app_dirs
                         if d.get("first") is not None or d.get("last") is not None]
            # Accumulate per app direction: several harvest
            # directions can merge into one app direction.
            merged = {}
            for fd, days in dirs.items():
                ad = pair_direction(station, key, fd, app_dirs, line)
                if not ad and len(app_names) == 1:
                    ad = app_names[0]
                if not ad and not app_names:
                    ad = derived_direction(station, fd, line, key)
                    if ad:
                        full_only.append((station, raw_key, fd, ad))
                if not ad:
                    unmatched.append((station, raw_key, fd))
                    continue
                paired += 1
                buckets = merged.setdefault(
                    ad, {"w": set(), "e": set(), "sw": set(), "se": set(),
                         "tw": {}, "te": {}, "lg": {}})
                has_fri = "周五" in days
                for dt, day in days.items():
                    mins, short, terminus = minutes_of(day)
                    for lg in day.get("legend") or []:
                        rgb = lg.get("rgb") or [0, 0, 0]
                        buckets["lg"][lg.get("terminus", "")] = \
                            "#%02X%02X%02X" % tuple(rgb[:3])
                    if dt in ("工作日", "工作日1", "周五"):
                        buckets["w"] |= mins; buckets["sw"] |= short
                        buckets["tw"].update(terminus)
                    elif dt == "双休日":
                        buckets["e"] |= mins; buckets["se"] |= short
                        buckets["te"].update(terminus)
                    elif dt == "工作日双休日中线":
                        buckets["w"] |= mins; buckets["e"] |= mins
                        buckets["sw"] |= short; buckets["se"] |= short
                        buckets["tw"].update(terminus); buckets["te"].update(terminus)
                    elif dt == "无后缀":
                        if has_fri:
                            buckets["e"] |= mins; buckets["se"] |= short
                            buckets["te"].update(terminus)
                        else:
                            buckets["w"] |= mins; buckets["e"] |= mins
                            buckets["sw"] |= short; buckets["se"] |= short
                            buckets["tw"].update(terminus); buckets["te"].update(terminus)
                    else:
                        print("unknown day type", dt, station, raw_key, fd)
            for ad, buckets in merged.items():
                entry = {k: sorted(v) for k, v in buckets.items()
                         if k in ("w", "e", "sw", "se") and v}
                for k in ("tw", "te"):
                    if buckets[k]:
                        entry[k] = {str(m): buckets[k][m]
                                    for m in sorted(buckets[k])}
                if buckets["lg"]:
                    entry["lg"] = [{"c": c, "t": t}
                                   for t, c in buckets["lg"].items() if t]
                if not entry:
                    continue
                out.setdefault(station, {}).setdefault(key, {})[ad] = entry
                # Validation only (never edits app data): full-table
                # first/last vs the app's first/last for this dir.
                app_dir = next((d for d in app_dirs if d["dir"] == ad), None)
                all_mins = buckets["w"] | buckets["e"]
                if app_dir and all_mins:
                    f_full = min(all_mins, key=svc_min)
                    l_full = max(all_mins, key=svc_min)
                    for label, fm, am in (("first", f_full, to_min(app_dir.get("first"))),
                                          ("last", l_full, to_min(app_dir.get("last")))):
                        if am is not None and abs(svc_min(fm) - svc_min(am)) > 10:
                            big_diffs.append((station, key, ad, label,
                                              fmt(fm), fmt(am)))

    dst = os.path.join(REPO, "web/timetable/bj-full.json")
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    n_dirs = sum(len(d) for s in out.values() for d in s.values())
    n_deps = sum(len(v.get("w", [])) + len(v.get("e", []))
                 for s in out.values() for d in s.values() for v in d.values())
    print("bj-full.json: %d stations, %d directions, %d departures, %d bytes"
          % (len(out), n_dirs, n_deps, os.path.getsize(dst)))
    n_term = sum(len(v.get("tw", {})) + len(v.get("te", {}))
                 for s in out.values() for d in s.values() for v in d.values())
    n_lg = sum(1 for s in out.values() for d in s.values() for v in d.values() if v.get("lg"))
    print("short-route termini tagged: %d, directions with legend: %d" % (n_term, n_lg))
    print("paired %d, unmatched %d, full-only %d" % (paired, len(unmatched), len(full_only)))
    for u in unmatched:
        print("  UNMATCHED", u)
    for u in full_only:
        print("  FULL-ONLY", u)
    print("first/last diffs >10min vs app (validation only): %d" % len(big_diffs))
    for d in big_diffs[:30]:
        print("  DIFF", d)

    # --- station-info/bj.json ---
    info = load(os.path.join(HARVEST, "station-info.json"))
    loc_names = load(os.path.join(HARVEST, "all_stations.json"))
    si = {}
    for loc, v in info.items():
        name = loc_names.get(loc) or v.get("stationName")
        if not name:
            continue
        exits = []
        for e in v.get("exits") or []:
            near = [x.strip().rstrip("；。") for x in (e.get("nearby") or [])]
            near = [x for x in near if x]
            label = (e.get("name") or "") + "口"
            if e.get("desc"):
                label += "（%s）" % e["desc"]
            if near:
                label += "：" + "、".join(near)
            exits.append(label)
        facs = []
        for grp in v.get("facilitys") or []:
            for item in grp.get("data") or []:
                desc = item.get("contentDesc") or ""
                lines = [ln.strip() for ln in desc.split("\n")]
                lines = [ln for ln in lines if ln and not ln.endswith("：无")]
                text = item.get("name") or ""
                if lines:
                    text += "：" + "；".join(lines)
                if text:
                    facs.append(text)
        if exits or facs:
            si[name] = {"exits": exits, "facilities": facs}
    dst2 = os.path.join(REPO, "web/station-info/bj.json")
    os.makedirs(os.path.dirname(dst2), exist_ok=True)
    with open(dst2, "w", encoding="utf-8") as f:
        json.dump(si, f, ensure_ascii=False, separators=(",", ":"))
    print("station-info/bj.json: %d stations, %d bytes"
          % (len(si), os.path.getsize(dst2)))


if __name__ == "__main__":
    main()
