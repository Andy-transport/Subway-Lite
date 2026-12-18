# Audit 48-city data coverage (2026-12-13, 26A71 report item:
# 36 missing timetable keys / 201 all-empty first-last /
# 140 missing coordinates). Replicates the report's definitions
# against the local sources — it only reports gaps, it never
# invents timetable or coordinate data to fill them.
#
# Definitions (per city, station names de-duplicated from the
# city's stations.json, the same list build.sh puts in
# timetable/index.json):
#   missing-key : station name absent from timetable/<city>.json
#   all-empty   : record exists but every direction of every
#                 line has neither first nor last train
#   no-coords   : station name absent from latlng/latlng-<city>.json
#   one-sided   : direction records with only first or only last
#
# Usage: python3 web/audit_data_coverage.py [--names]
import json
import os
import sys

BASE = os.path.dirname(os.path.abspath(__file__))

CITIES = [
    ("bj", "北京", ""), ("sy", "沈阳", "shenyang"), ("sh", "上海", "shanghai"),
    ("hb", "哈尔滨", "harbin"), ("dl", "大连", "dalian"), ("jh", "金华", "jinhua"),
    ("cz", "常州", "changzhou"), ("cq", "重庆", "chongqing"), ("cc", "长春", "changchun"),
    ("sz", "深圳", "shenzhen"), ("cd", "成都", "chengdu"), ("qd", "青岛", "qingdao"),
    ("sjz", "石家庄", "shijiazhuang"), ("gz", "广州", "guangzhou"), ("nj", "南京", "nanjing"),
    ("wh", "武汉", "wuhan"), ("hz", "杭州", "hangzhou"), ("zz", "郑州", "zhengzhou"),
    ("xa", "西安", "xian"), ("su", "苏州", "suzhou"), ("hf", "合肥", "hefei"),
    ("jn", "济南", "jinan"), ("cs", "长沙", "changsha"), ("fz", "福州", "fuzhou"),
    ("km", "昆明", "kunming"), ("nc", "南昌", "nanchang"), ("ly", "洛阳", "luoyang"),
    ("dg", "东莞", "dongguan"), ("ty", "太原", "taiyuan"), ("nt", "南通", "nantong"),
    ("lz", "兰州", "lanzhou"), ("hhht", "呼和浩特", "hohhot"), ("tz", "台州", "taizhou"),
    ("hk", "香港", "hongkong"), ("xz", "徐州", "xuzhou"), ("xm", "厦门", "xiamen"),
    ("wuhu", "芜湖", "wuhu"), ("wz", "温州", "wenzhou"), ("wlmq", "乌鲁木齐", "urumqi"),
    ("sx", "绍兴", "shaoxing"), ("nb", "宁波", "ningbo"), ("nn", "南宁", "nanning"),
    ("gy", "贵阳", "guiyang"), ("fs", "佛山", "foshan"), ("chuzhou", "滁州", "chuzhou"),
    ("mo", "澳门", "macau"), ("tj", "天津", "tianjin"), ("wx", "无锡", "wuxi"),
]


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main():
    show_names = "--names" in sys.argv
    totals = {"stations": 0, "missing": 0, "empty": 0, "nocoords": 0, "onesided": 0}
    print(f"{'city':<8} {'stations':>8} {'missing':>8} {'all-empty':>9} {'no-coords':>9} {'one-sided':>9}")
    for key, name, folder in CITIES:
        stations = load(os.path.join(BASE, folder, "stations.json"))
        names = list(dict.fromkeys(s["n"] for s in stations))
        timetable = load(os.path.join(BASE, "timetable", key + ".json"))
        latlng = load(os.path.join(BASE, "latlng", "latlng-" + key + ".json"))
        missing = [n for n in names if n not in timetable]
        empty, onesided = [], 0
        for n in names:
            if n not in timetable:
                continue
            entries = []
            for dirs in (timetable[n] or {}).values():
                if isinstance(dirs, list):
                    entries += [e for e in dirs if isinstance(e, dict)]
            if not any(e.get("first") or e.get("last") for e in entries):
                empty.append(n)
            onesided += sum(1 for e in entries if bool(e.get("first")) != bool(e.get("last")))
        nocoords = [n for n in names if not latlng.get(n)]
        print(f"{name:<8} {len(names):>8} {len(missing):>8} {len(empty):>9} {len(nocoords):>9} {onesided:>9}")
        if show_names:
            for label, lst in (("missing", missing), ("all-empty", empty), ("no-coords", nocoords)):
                if lst:
                    print(f"  {label}: {'、'.join(lst)}")
        totals["stations"] += len(names)
        totals["missing"] += len(missing)
        totals["empty"] += len(empty)
        totals["nocoords"] += len(nocoords)
        totals["onesided"] += onesided
    print(f"{'TOTAL':<8} {totals['stations']:>8} {totals['missing']:>8} "
          f"{totals['empty']:>9} {totals['nocoords']:>9} {totals['onesided']:>9}"
          f"  ({len(CITIES)} cities)")


if __name__ == "__main__":
    main()
