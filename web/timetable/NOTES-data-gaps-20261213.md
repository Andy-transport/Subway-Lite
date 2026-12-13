# Data-gap audit 2026-12-13 (local only, no push)

Audit: `python3 web/audit_data_coverage.py` — 48 cities, 6,673 stations,
36 missing timetable keys, 201 all-empty first/last, 135 missing
coordinates (one-sided 35 -> 33 after the Wenzhou fix below).

## Wuhan Yangluo Line (21) direction label — FIXED

Routes already include 中一路/新春 (12号线连接线, opened 2026-10-29,
through-operated with Yangluo Line; termini now 中一路—金台, 18
stations; 中一路 last departure 22:30, 金台 22:00). Local first/last
times were already extension-adjusted (中一路往金台 06:00/22:30,
新春 06:02/22:32, 后湖大道 06:04/22:34; westbound lasts
百步亭花园路 22:43 -> 后湖大道 22:45 -> 新春 22:47) but every
westbound `dir` still said 后湖大道. Renamed all 18 westbound entries
in `wh.json` to 中一路; no times changed. Official operator site
(whrt.gov.cn) returned no indexed result; sources are municipal
papers quoting the operator:
- https://whwb.cjn.cn/html/2026-10/29/content_152971_3963406.htm
- http://wh.bendibao.com/traffic/20261029/201635.shtm

## Foshan / Xiamen / Wenzhou opening status

- Foshan: 广佛线 (新城东—沥滘), 2号线 (南庄—广州南站), 3号线
  (佛山大学—顺德学院站, fully connected 2026-06-18, 佛山站 opened
  2026-07-01) all operating; local termini match. 68 all-empty
  stations = intermediate stations only (termini filled).
  https://zh.wikipedia.org/wiki/%E4%BD%9B%E5%B1%B1%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF
- Xiamen: 1/2/3号线 operating; 4号线 (集美软件园北—前浯, 8 stations,
  08:00-20:00) and 6号线 (角江路—华侨大学, 17 stations, 06:00-23:00)
  in free trial operation since 2026-09-16 (local `trial: true`
  already set; 西岩/翔安机场/石美/龙江明珠/陈井 not in local station
  lists, correctly absent). 2号线鼎美/马銮中心 opened 2026-09-16.
  53 all-empty = mostly 1/2/3号线 intermediates.
  FIXED: 2号线 termini last 22:30 -> 23:00 both directions
  (2026-09-16 adjustment; intermediate times already reflected it).
  http://epaper.xmrb.com/xmrb/pdf/202609/15/0dd0cbf6-64da-45c8-9785-624855839165.pdf
- Wenzhou: S1 (桐岭—双瓯大道) and S2 (东山—清东路) operating;
  S1 termini match (non-Friday). 31 all-empty = intermediates.
  FIXED: S2 termini last filled, 东山往清东路 21:26, 清东路往东山
  21:36 (non-Friday standard; Friday extensions excluded per
  NOTES.md convention).
  https://m.wz.bendibao.com/traffic/75922.shtm
  https://zh.wikipedia.org/wiki/%E4%B8%9C%E5%B1%B1%E7%AB%99_(%E6%B8%A9%E5%B7%9E%E5%B8%82)
  https://zh.wikipedia.org/wiki/%E6%B8%85%E4%B8%9C%E8%B7%AF%E7%AB%99

Intermediate-station first/last for these three cities NOT filled:
no official per-station table was retrievable, and aggregator tables
conflict with each other and with existing local values (e.g. Xiamen
1号线将军祠往岩内 last 22:34 local vs 23:04 aggregator). Filling
from them would be fabrication-grade; left blank.

## Other gaps (classification only, nothing filled)

- Missing keys 36: 青岛6号线 17 + 1号线 1, 澳门氹仔线 9, 无锡S1 9.
- All-empty 201: 佛山 68, 厦门 53, 温州 31, 南宁4号线, 贵阳3号线,
  乌鲁木齐2号线, 宁波12号线, 长沙2号线西延段, 香港馬場 1 — newer
  lines/segments with termini-only data.
- No coordinates 135: 重庆 59 (2/3号线), 北京亦庄T1 12, 澳门 15,
  大连 13 (incl. 大连站, 13号线 8), 长春 11, 沈阳 6, 上海 6, others.

## OSM track fallback, 56 unmatched pairs — no break except 1

Unmatched: 广州 32 (12号线 all 17, 14号线东段 15), 大连3号线 11,
苏州 11 (3号线尾 2, 6号线尾 2, 7号线尾 7), 西安西户线 1,
合肥7号线 1. `RealMapView.computeLinePaths` draws one polyline per
line; fallback segments append Catmull-Rom curve + station pin in
the same polyline, and track->fallback / fallback->track joints are
continuous (prevCoord carries over). Simulated all 8 affected lines:
continuous end to end. Exceptions, both data not code:
- 大连站 has no lat/lng and no OSM track, so 3号线 starts at 香炉礁
  on the real map (first segment undrawn). No coordinate source in
  repo; not invented.
- 合肥南艳湖北/一六八中学 share (near-)identical coordinates
  (~5 m apart), so that segment is a point; pins overlap.
Long straight fallbacks to be aware of (continuous, just chorded):
西安西户线 24.5 km single segment, 广州14号线从化客运站>东风
22.0 km (branch/main concatenated in station list), 广州12号线
广州体育馆>二沙岛 8.3 km. No code change made.

## Third-party list OSM entry

Native `sdk.body` (SettingsStrings.swift) already had item 12
OpenStreetMap/ODbL in zh-Hans/zh-Hant/en. Web `template.html`
`sdk.body` stopped at item 11; added item 12 in all three languages,
wording copied verbatim from native. jsdom mount test
(tests/test_b06_b07_trip.js) passes after the edit.
