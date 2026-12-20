# Shenyang timetable — notes (sy.json)

## What this file is

First/last train times for the 6 operating Shenyang Metro lines (1, 2, 3, 4, 9, 10),
144 stations, 318 direction entries (306 with first+last, 12 null — the outward
direction at the 12 line termini). Station keys and line termini follow
`web/shenyang/stations.json` and `web/shenyang/routes.json` exactly.
Format: `{"<station>": {"<lineKey>": [{"dir": "<terminus>", "first": "HH:MM",
"last": "HH:MM"}, ...]}}`, two entries per station-line, ordered
[first terminus, second terminus] per routes.json. Null first/last = that
direction does not run from the station.

## Season: WINTER timetable (current as of 2026-11-15)

- **Valid 2026-11-01 to 2027-03-31.** From 2026-11-01, Lines 1, 2, 4, 9, 10 last
  departures from termini are 22:20 (summer 23:00); first trains unchanged.
- **Refresh due 2027-04-01 (summer timetable).** For Lines 1, 2, 4, 9, 10 the
  summer lasts are the winter lasts + 40 min (termini back to 23:00); firsts
  unchanged. Line 3 needs its own rules (see below) — do not just +40 it.
  Line 3 full-route last departures (李达/方家栏 21:30) are the same in both
  seasons; the 甘官↔方家栏 shuttle runs only in winter (summer: 甘官↔方家栏
  last 23:00).

## Method per line

- **Lines 1, 2, 4:** summer per-station tables read in full; winter lasts =
  summer lasts − 40 min, firsts unchanged. Spot-checked against Wikipedia
  station pages (summer/winter pairs): 青年大街 (L1/L2), 沈阳北站 (L2/L4),
  工业展览馆 (L2), 植物园 (L1), 东陵公园 (L1 westbound) — all exactly −40.
- **Line 3:** summer per-station tables (bendibao + Wikipedia station pages)
  converted by the two-routing rule below, verified against Wikipedia winter
  values at 7 stations in both directions (see "Line 3 caveat").
- **Lines 9, 10:** winter tables taken directly as published by icauto
  (previous winter's tables under the same 22:20 rule), cross-checked against
  bendibao summer − 40 min (Line 10: 32/38 station-directions exact, ±1 min at
  6; Line 9: 33/42 exact, ±1 at 9 — icauto values used as published).

## Line 3 caveat — READ THIS before using the data

Line 3 runs two routings after 21:30. The file has one slot per direction,
so the "last" toward 李达 east of 甘官 is the **half-route train terminating
at 甘官** — it is the last westbound departure, but passengers can only ride
as far as 甘官.

- 往方家栏: stations 李达..余良 unchanged from summer (full-route only, last
  departure from 李达 21:30); stations 甘官..方家栏 = summer − 40 (shuttle,
  last departure from 甘官 22:20).
- 往李达: stations 李达..甘官 unchanged (full-route, last departure from
  方家栏 21:30); stations 千岛湖街..江东街 = full-route last + 50 min
  (half-route train to 甘官); 方家栏 itself = 22:20 (last shuttle departure).
- Background (甘官站/方家栏站 Wikipedia): "22时08分后不再开出往李达的列车，
  此时间后所有西向列车以本站为终点站"; "夜间甘官区间车在本站台清车，不再
  前往余良至李达沿途各站". 方家栏: "全程往李达：21:30 半程往甘官：23:00/22:20"
  (summer/winter).
- Verified: half-route formula (full-route + 50) matches Wikipedia winter
  values at 南阳湖街 22:53, 大通湖街 22:50, 砂阳 22:42, 方型广场 22:36,
  工业展览馆 22:32, 文富路 22:26, 富民街 22:24; 往方家栏 winter values match
  at the same 7 stations (22:25, 22:27, 22:36, 22:42, 22:46, 22:51, 22:53).
- Consequence visible in the data: 往李达 lasts jump from 22:08 at 甘官 to
  22:55 at 千岛湖街 — that is correct (shuttle/full-route boundary), not an
  error. The app should ideally label these trains "终点站 甘官".

## Known uncertainties (±1 min)

- **Line 4:** Wikipedia shows −39 (not −40) at two checkpoints: 砂阳
  (23:24/22:45, 23:33/22:54) and 沈阳北站往正新路 (23:37/22:58). File uses
  −40 (matches the official 22:20 terminus departure + summer running
  times); the −39s are 1-min running-time differences. Affected stations may
  be off by 1 min.
- **Lines 9/10:** icauto winter values differ from bendibao summer − 40 by
  ±1 min at 9 (L9) / 6 (L10) station-directions; icauto values used as
  published. Line 10 icauto first trains are +1 min vs bendibao summer at
  塔湾街 (05:38 vs 05:37), 长江街 (05:45 vs 05:44), 陵东街 (05:50 vs 05:49),
  北塔 (05:52 vs 05:51) — icauto values used.
- **Line 1 — Wikipedia discrepancies (file uses derived values):** 前陵站
  Wikipedia shows 往十三号街 23:15/22:45 (−30, outlier) and 往双马
  24:02/23:24 (−38); 东陵公园站往双马 24:04/23:28 (−36). These contradict
  neighbouring stations (植物园 exactly −40 both directions; 东陵公园
  westbound exactly −40) and the 22:20 双马 departure + 15-min travel
  (→ 22:35 at 前陵). File: 前陵 22:35 / 23:22, 东陵公园往双马 23:24.

## Mid-line first trains (as published, not errors)

- Line 2 toward 桃仙机场: 航空航天大学 / 中医药大学 / 市图书馆 / 白塔河路
  first train 06:00 (later than the 05:57–06:04 pattern around them — trains
  start mid-line); toward 蒲田路: 全运路 / 创新一路 first train 05:30.
- Line 9: 曹仲 toward 怒江公园 first train 05:30; 浑河站 toward 建筑大学
  first train 05:30.

## Excluded / ambiguous stations

None. All 144 stations in stations.json are covered, with exactly the lines
routes.json assigns to each. No Line 6 stations included (Line 6 still under
construction). No station name was ambiguous.

## Sources actually read (2026-11-15)

- Summer Line 1 full table (32 stations): TravelChinaGuide
  http://www.travelchinaguide.com/cityguides/liaoning/shenyang/subway-line1.htm
  (updated 2026-09-30). Spot-checked vs bendibao per-station pages: 前陵
  (06:32/00:02, 05:45/23:15), 植物园 (06:44/00:14, 05:32/23:02),
  双马 (05:30/23:00) — all match.
- Summer Line 2 full table (33 stations): bendibao
  https://sy.bendibao.com/ditie/xl_11.shtml (crawled 2026-11-13) — identical
  to TravelChinaGuide
  http://www.travelchinaguide.com/cityguides/liaoning/shenyang/subway-line2.htm
  (updated 2026-10-13) at every row checked.
- Summer Line 4 full table (23 stations): bendibao
  https://sy.bendibao.com/ditie/shike_706.shtml
- Summer Line 9 full table (23 stations): bendibao
  http://sy.bendibao.com/ditie/xl_305.shtml
- Summer Line 10 full table (21 stations): bendibao
  http://sy.bendibao.com/ditie/xl_553.shtml
- Winter Line 9 full table: icauto https://m.icauto.com.cn/chuxing/dt_315.html
- Winter Line 10 full table: icauto https://www.icauto.com.cn/chuxing/dt_309.html
- Line 3: bendibao per-station pages (m.sy.bendibao.com/ditie/zd_<slug>.shtml)
  for 李达, 铁西汽车工厂, 中德大街, 千岛湖街, 南李官, 凌空, 南八马路,
  嘉兴街, 三好街, 中科院金属所, 南塔, 甘官, 方家栏, 余良; plus
  zh.wikipedia.org station pages for 马贝站, 细河悠谷站, 翟家站, 工业大学站
  (沈阳市), 宁官站, 南阳湖街站, 大通湖街站, 砂阳站, 方型广场站,
  工业展览馆站, 文富路站, 富民街站, 江东街站, 甘官站, 方家栏站 (most with
  夏/冬 pairs).
- Winter-rule confirmation: bendibao
  https://sy.bendibao.com/traffic/2024913/80446.shtm ; 沈阳日报/沈阳晚报 via
  Sina https://finance.sina.cn/2026-11-04/detail-inixnyrh9627712.d.html
  (2026-11-04); Weibo/沈阳晚报 http://weibo.com/2/detail/5359622271536311
- Cross-checks: 沈阳北站站, 青年大街站, 前陵站, 植物园站 (沈阳市),
  东陵公园站, 双马站, 十三号街站 Wikipedia pages; Line 1/2/3/4/9/10
  Wikipedia line articles.

## Rejected / unusable sources

- icauto Line 1 pages (22 stations, terminus 黎明广场 — pre-2025-06-30
  extension) and icauto Line 2 pages (26 stations, terminus 全运路 —
  pre-2023-09-29 south extension): stale, not used.
- No icauto Line 3 or Line 4 page found; no wayschina Shenyang page found
  (searched; Beijing equivalent is wayschina.com/ja/metro/beijing/last-trains).
- The bendibao winter article's per-station tables are images, not readable
  as text.
- dushiquan Line 1 page (https://jt.dushiquan.net/shenyang/line_193/) shows
  pre-extension data — not used.
- No Shenyang Metro official per-station timetable page was found in a
  readable form.

## Validation performed

- JSON parses; keys == exactly the 144 names in stations.json; every
  line-station matches routes.json; every lineKey in {1,2,3,4,9,10}; every
  dir is a terminus of its line; all times match HH:MM (00–23) or null;
  first < last wherever both present.
- Cross-check asserts in the generator passed for Lines 1–4 and 9–10
  (Wikipedia station-page winter values) and the 7 Line 3 stations above.
- Last-train monotonicity along each line/direction verified; the only
  exception is the expected Line 3 往李达 drop at 甘官 (22:55 → 22:08,
  shuttle/full-route boundary).
- Coverage: 144/144 stations have both first+last for every running
  direction; 0 stations missing; 0 last-only stations. (The 12 null entries
  are termini outward directions, which do not run.)

## Line 1 大小交路 (26C35, 2026-12-20)

Since the east extension opened 2025-06-30, Line 1 runs 大交路
十三号街—双马 and 小交路 十三号街—东大营街 alternating 1:1
（辽宁日报 2025-07-01). The 7 stations east of 东大营街
（农业大学、前陵、东陵公园、水泉、伯官北大街、植物园、双马）
see only big-routing trains, so their headway is twice the
small-routing range: weekday morning peak 3/6 min, evening peak
4/8 min (official minimums). Other periods: the app's existing
estimated headway model for the small range, doubled east of
东大营街, labelled 预估 — no per-train minutes invented.
First/last in sy.json unchanged. Model data:
`timetable/sy-line1-routing.json`; implementation in
`NativeTabData.estimatedHeadway` (destination-aware for route
planning), mirrored in AppIntents/WidgetData/template.html
next-train grids.
