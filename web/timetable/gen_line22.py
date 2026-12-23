#!/usr/bin/env python3
"""接入北京22号线首末班 + 逐分钟推算时刻表 (C65, 2026-12-23).

Sources (user-supplied):
- Photo 首末班车时间表 (22号线首末班车时间): first/last per station.
  Pink values = 作者推测 (per photo footnote). Pink stations:
  甘露园 运河商务区 芙蓉西路 北运河东 齐心庄 马昌营.
- Docx 北京地铁22号线全线各站站台分时段列车时刻表-v3 (推算版):
  per-minute weekday/weekend grids, parsed by parse_line22_docx.py
  into sections.json. Blue minutes = 小交路 (红庙—潞源东).

Writes:
- bj.json: "22" first/last dirs (dir 红庙 / 平谷, shortDir 潞源东
  where the photo gives a 小交路 last; "est": 1 on pink stations).
- bj-full.json: "22" minute grids with "est": 1 — derived, never
  presented as operator-published (app labels 预估).

Opening date unified 2026-12-26 (app-side gate, not data).
潞源东往平谷 has a first (05:59) in the photo but no last and no
docx grid; last stays null (blank stays blank) and the app's
estimated grid fills it, labelled 预估.
Usage: gen_line22.py <sections.json>
"""
import json, sys, os

HERE = os.path.dirname(os.path.abspath(__file__))

# station: (westFirst, westLast, eastFirst, eastLast, eastShortLast)
# west = 开往红庙, east = 开往平谷, short = 小交路开往潞源东末班.
PHOTO = [
    ("红庙", None, None, "05:30", "22:00", "23:00"),
    ("慈云寺", "05:57", "23:12", "05:31", "22:01", "23:01"),
    ("甘露园", "05:54", "23:09", "05:34", "22:04", "23:04"),
    ("定福庄", "05:50", "23:05", "05:37", "22:07", "23:07"),
    ("管庄", "05:46", "23:01", "05:41", "22:11", "23:11"),
    ("永顺", "05:43", "22:57", "05:45", "22:15", "23:15"),
    ("运河商务区", "05:40", "22:54", "05:48", "22:18", "23:18"),
    ("芙蓉西路", "05:37", "22:51", "05:51", "22:21", "23:21"),
    ("北运河东", "05:34", "22:38", "05:54", "22:24", "23:24"),
    ("潞源", "05:31", "22:46", "05:57", "22:27", "23:27"),
    ("潞源东", "05:30", "22:44", "05:59", None, None),
    ("燕郊", "06:07", "22:36", "05:30", "22:36", None),
    ("神威大街", "06:03", "22:33", "05:33", "22:41", None),
    ("潮白大街", "06:00", "22:30", "05:36", "22:44", None),
    ("高楼", "05:55", "22:25", "05:41", "22:48", None),
    ("齐心庄", "05:49", "22:19", "05:47", "22:54", None),
    ("马坊物流港", "05:42", "22:12", "05:53", "23:01", None),
    ("马昌营", "05:36", "22:06", "06:00", "23:08", None),
    ("国农港", "05:32", "22:02", "06:04", "23:12", None),
    ("平谷", "05:30", "22:00", None, None, None),
]
PINK = {"甘露园", "运河商务区", "芙蓉西路", "北运河东", "齐心庄", "马昌营"}

def main():
    sections = json.load(open(sys.argv[1]))
    photo = {r[0]: r[1:] for r in PHOTO}
    assert len(photo) == 20

    # Cross-check docx headers against the photo.
    checked = 0
    for s in sections:
        wf, wl, ef, el, esl = photo[s["station"]]
        if s["dirText"].startswith("红庙"):
            assert (s["first"], s["last"]) == (wf, wl), s
            assert s["shortLast"] is None, s
        else:
            assert s["dirText"].startswith("平谷"), s
            assert (s["first"], s["last"], s["shortLast"]) == (ef, el, esl), s
        # Grid endpoints: first minute = first train; last minute =
        # short last where present, else full last.
        def hm(t):
            return int(t[:2]) * 60 + int(t[3:])
        assert s["minutes"][0] == hm(s["first"]), s["station"]
        assert s["minutes"][-1] == hm(s["shortLast"] or s["last"]), s["station"]
        assert s["minutes"] == sorted(set(s["minutes"]))
        assert all(m in s["minutes"] for m in s["short"])
        if s["short"]:
            assert s["short"][-1] == hm(s["shortLast"]), s["station"]
        checked += 1
    print(f"docx sections cross-checked vs photo: {checked}")

    # bj.json first/last
    bj_path = os.path.join(HERE, "bj.json")
    bj = json.load(open(bj_path))
    for name, wf, wl, ef, el, esl in PHOTO:
        west = {"dir": "红庙", "first": wf, "last": wl}
        east = {"dir": "平谷", "first": ef, "last": el}
        if esl:
            east["shortDir"] = "潞源东"
            east["shortLast"] = esl
        if name in PINK:
            west["est"] = 1
            east["est"] = 1
        bj.setdefault(name, {})["22"] = [west, east]
    with open(bj_path, "w") as f:
        json.dump(bj, f, ensure_ascii=False)
    print("bj.json: 22号线 20 stations written")

    # bj-full.json minute grids (estimated)
    full_path = os.path.join(HERE, "bj-full.json")
    full = json.load(open(full_path))
    grids = {}
    for s in sections:
        direction = "红庙" if s["dirText"].startswith("红庙") else "平谷"
        g = grids.setdefault(s["station"], {}).setdefault(direction, {})
        g["w" if s["day"] == "weekday" else "e"] = s["minutes"]
        if s["short"]:
            key = "sw" if s["day"] == "weekday" else "se"
            g[key] = s["short"]
            g["tw" if s["day"] == "weekday" else "te"] = {
                str(m): "潞源东" for m in s["short"]}
    for station, dirs in grids.items():
        for direction, g in dirs.items():
            assert "w" in g and "e" in g, (station, direction)
            g["est"] = 1
            if "sw" in g or "se" in g:
                g["lg"] = [{"c": "#1D4ED8", "t": "潞源东"}]
        full.setdefault(station, {})["22"] = dirs
    with open(full_path, "w") as f:
        json.dump(full, f, ensure_ascii=False, separators=(",", ":"))
    n = sum(len(d) for d in grids.values())
    print(f"bj-full.json: 22号线 {len(grids)} stations, {n} directions written")

if __name__ == "__main__":
    main()
