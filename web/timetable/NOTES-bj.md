# NOTES-bj.md — Beijing first/last train timetable (bj.json)

Companion notes for `bj.json`. Built 2026-11-15 (local only; no push/build).
Parent compiles the project-level `NOTES.md`; this file is the Beijing
timetable's own record: sources, exclusions, tiebreak decisions, gaps, flags.

## Coverage summary

- `bj.json`: **415 of 418** stations in `stations.json`; **526** (station,line) pairs.
- **414** stations have both first+last on every direction.
- **1** station is last-only: 文华路 (13X 往天通苑东 — first missing, last 23:08).
- **3** stations have no timetable entry at all:
  - 潞阳 — in `stations.json` but on no line in `routes.json` (Line 6 ends at 潞城).
  - 红庙 — in app Line 6 only, but no Line 6 trains stop there (see below).
  - 龙泽西 — in app Line 13 only, but no Line 13 trains stop there (see below).
- **6** (station,line) pairs in `routes.json` were omitted (no service): see
  "App-vs-reality omissions" below.
- Validation passed: JSON parses; every station key is in `stations.json`;
  every lineKey is in the allowed list; every `dir` is a real terminus of
  that line (or 内环/外环 for the Line 2 / Line 10 loops); all times match
  `HH:MM` (past-midnight written as `00:xx`).

## Format

`{"<station>": {"<lineKey>": [{"dir": "<terminus>", "first": "HH:MM",
"last": "HH:MM"}, ...]}}`. Two entries per (station,line) — one per
direction. At a terminus the outward direction is present with
`first: null, last: null` (it does not run from that station). Loops
(Line 2, Line 10) use `dir` = 内环 / 外环. A `null` first (or last) on a
direction that does run means that value could not be sourced (gap);
only 文华路 13X 往天通苑东 is affected (first missing).

Sun–Thu (regular weekday) times are used throughout. Lines 1 and 2 run
later last trains on Fri/Sat; those extended times are NOT used.

Short-turn / half-train lasts are NOT used for the terminus direction —
only the last FULL train to the terminus counts (e.g. Line 4 往天宫院
22:35, not 往公益西桥 22:48; Line 6 往草房/海淀五路居; 13X 往霍营东).

## Sources (all pages actually read; bjsubway.com is unreachable — never retried)

Primary per-station first+last: **都市圈 dushiquan**
`https://jt.dushiquan.net/beijing//schedule/` and detail pages
`https://jt.dushiquan.net/beijing/schedule/{91..119}.html`
(91=1, 92=2内环, 93=2外环, 94=4, 95=5, 96=6, 97=7, 98=8, 99=9,
100=10外环, 101=10内环, 102=11, 103=13, 104=14, 105=15, 106=16, 107=17,
108=19, 109=S1, 112=CP, 113=DAX, 114=FS房山线, 115=AP, 116=XJ, 117=燕房线,
118=T1, 119=YZ). Used for most lines, but see the per-line notes: dushiquan
is STALE for Line 2 lasts (Fri/Sat), Line 4 firsts (termini) and lasts,
Line 7 westbound lasts, Line 11, and Line 17 (pre-2025-12-27).

Last trains: **wayschina** `https://wayschina.com/ja/metro/beijing/last-trains`
(last verified 2026-10-04 per page). Used for Line 4 lasts and DAX lasts
only. It is systematically ~5–15 min LATE mid-line on Lines 4, 7, 13, 15,
YZ, DAX, Line 1 westbound and Line 11; its Line 3 columns are SWAPPED;
its Line 12, CP and 13X toward-马连洼 lasts are unreliable (see below).

Cross-check / gap-fill: **北京本地宝 bendibao** per-line tables
(`bj.bendibao.com/ditie/xl_*.shtml`; Line 16 = xl_665, Line 15 = xl_203,
Line 19 = xl_670, Line 1 table `http://bj.bendibao.com/ditie/time.shtml`).
Bendibao Line 5 is 1–2 min earlier than Wikipedia throughout; bendibao
Line 15 is internally scrambled (do not use as primary); bendibao Line 19
is WRONG for 北太平庄 and 新宫 (see Line 19) and 1–4 min off at
牛街/草桥/新发地 — use it only for 太平桥 and 景风门 firsts.

Tiebreaker (termini first/last only): **好评好报 gzhphb**
`https://www.gzhphb.com/cx/ditie_110000.html` (updated 2026-11-13) and
per-line `dt_*` pages. Its Line 2 entry (末班 22:15 both) and Line 10
station count (46) are wrong; do not trust blindly.

**Wikipedia station pages** (zh.wikipedia.org) — authoritative per-station
first/last for Lines 3, 12, 13X and the gap stations on Lines 5, 6, 8, 19,
FS, CP, plus 西直门站 (Line 2/4), 天宫院站/安河桥北站 (Line 4),
中国美术馆站 (Line 8), 望京站 (Lines 14/15), 北太平庄站, 蓟门桥站,
大钟寺站/光熙门站/安华桥站/和平西桥站/长春桥站/人民大学站/马甸桥站/
安贞桥站/蓝靛厂站/将台西站, 天通苑站/天通苑南站/立水桥站, 二里沟站/
平安里站/景风门站, 良乡大学城站/阎村站, 朱房北站, 安贞门站/大红门站,
太平庄站/回龙观西大街站/回龙观东大街站/霍营东站/马连洼站/天通苑东站,
经海路站, 新首钢站, 环球度假区站, 龙泽西站, 文华路站.

**knowledge.ivjn.us operator timetables** (queried from bjsubway.com
2026-10-28/29): Line 17 (full 20-station table — dushiquan's Line 17 is
stale), Line 6 (36 stations, separates full vs short-turn lasts), Line 7
(full table incl. 终到高楼金 short-turns), Line 11 (updated 2026-11-01).

**Railbox** `app.railbox.cn/station/<line>/<station>/?direction=<dir>` —
full weekday departure lists (first = earliest, last = latest). Used for
蓟门桥 Line 12 往四季青桥 (05:32/23:05), 新首钢 Line 11 (05:28/22:18),
环球度假区 Line 7 (05:09/22:59), 文华路 13X 往马连洼 (05:15/22:56).
CAUTION: its `direction` parameter is ignored/cached on some pages
(蓟门桥 东坝北 and 文华路 天通苑东 both returned the other direction's
timetable) — never trust it for the second direction at the same station.

**Official**: beijing.gov.cn 2024-12-15
`https://www.beijing.gov.cn/ywdt/gzdt/202412/t20241215_3965616.html`
(3号线/12号线/昌平线 termini) and 2025-12-28
`.../t20251228_4370895.html` (18号线 first train 05:09 from 霍营东).
**MTR (京港地铁) FAQ** `https://www.mtr.bj.cn/service/faq` (Line 4 firsts).
**dtxlt** `http://www.dtxlt.com/172.html` (Line 2 full Sun-Thu/Fri-Sat,
全程/半程 table).

## Excluded stations

### Timetable-only stations (not in `stations.json` at all — never emitted)
- 八角游乐园 (Line 1, closed), 模式口 (Line 11), 陶然桥 (Line 14),
  福寿岭 (Line 1), 万安 (XJ), 上岸 (S1), 植物园 (XJ old name — the
  station is now 国家植物园, which IS emitted under XJ).

### App-vs-reality omissions (in `routes.json`, but no trains serve them on
that line — the (station,line) pair is omitted entirely, NOT nulled)
- **红庙 / Line 6**: app lists it under Line 6 (金台路–十里堡); in
  reality it is a Line 14 station. ivjn Line 6 table (36 stations) and
  the Line 6 Wikipedia route map both omit it. The app does not list it
  under Line 14 either, so 红庙 has NO entry at all in bj.json.
- **安贞门 / Line 8**: app lists it under Line 8 and Line 10; in reality
  Line 10 only (the 8号线 through-running plan was abandoned; dushiquan
  Line 8 and wayschina Line 8 both omit it). Kept under Line 10 only.
- **龙泽西 / Line 13**: app lists it under Line 13 only; in reality it is
  a Line 18/13X station (opened 2025-12-27 as 18号线; Line 13 serves it
  only after the future split/re-routing). The app's 13X does not include
  it, so 龙泽西 has NO entry at all in bj.json.
- **经海路 / 同济南路 / 荣京东街 / T1**: app lists all three under T1
  (in addition to YZ); in reality YZ-only — T1 does not serve them
  (dushiquan T1 has 13 stations, Moovit 14, neither lists them). Kept
  under YZ only.
- **潞阳**: in `stations.json` but on no line in `routes.json` (Line 6
  ends at 潞城). No entry.

### Timetable-only stations on a line the app does carry (kept on the
correct line only)
- 高家园: in timetable Line 14 tables, but it is a Line 12 station — kept
  under Line 12 only (no Line 14 entry).
- 广渠门外: in timetable Line 17 tables, but it is a Line 7 station —
  kept under Line 7 only (no Line 17 entry).
- 红庙 on Line 14: see above (no Line 6 service either — omitted entirely).

### App-routes gaps (no timetable data exists for these pairs; the build
drops them automatically by only emitting lines in `routes.json`)
- 公主坟: no Line 1 in app (Line 10 only). 海淀黄庄: no Line 4 in app
  (Line 10 only). 花庄: no Line 7 in app (Line 1 only). 西局: no Line 10
  in app (Line 14 only). Line 19 app has no 陶然桥/菜户营/景泰
  (Line 14 stations).

## Per-line notes

- **1** (34/34): dushiquan eastbound (往环球度假区）; westbound REPLACED
  by bendibao 往苹果园 (full train to 苹果园 — dushiquan's 往古城 column
  is the short-turn to 古城, e.g. 公主坟 00:04 vs full 23:43). Fri/Sat
  extended lasts — Sun-Thu times used. Anomalies in bendibao (kept as
  sourced): 复兴门 last 23:55 and 天安门西 23:50 break monotonicity;
  四惠东 first 05:05 is later than 四惠 04:56. 苹果园 terminus
  往苹果园 05:09/22:47 are arrivals → null.
- **2** (18/18, loop 内环/外环）: firsts dushiquan (match dtxlt exactly
  at all 18 stations). Lasts REPLACED by dtxlt Sun-Thu 全程 (full-loop)
  lasts — dushiquan's lasts are the Fri/Sat extended times (e.g. 西直门
  外环 23:44 = dtxlt Fri-Sat 全程； Sun-Thu 全程 is 22:15). Confirmed by
  Wikipedia 西直门站 (外环 22:15 full / 内环 23:00). 半程 (half-loop)
  lasts run later (e.g. 东四十条 内环半程 23:16 / 外环半程 23:28 per
  Wikipedia 东四十条站) but are NOT used, per the full-train-only rule.
- **3** (10/10): Wikipedia for all 10 stations (fully coherent both
  directions). Wayschina DROPPED — its two direction columns are SWAPPED
  (e.g. 工人体育场 wayschina 23:27/23:14 vs Wikipedia 往东四十条 23:12 /
  往东坝北 23:26). Official termini (beijing.gov.cn): 东坝北 05:05/22:50,
  东四十条 05:35/23:25.
- **4** (34/34): lasts wayschina (confirmed by gzhphb, bendibao index,
  Wikipedia 国家图书馆/人民大学/平安里: last departures 安河桥北
  22:35 / 天宫院 22:45, not dushiquan 22:20/22:38). Firsts: dushiquan
  EXCEPT the termini and three Wikipedia-verified stations — MTR
  (京港地铁, the operator) + Wikipedia give 天宫院 往安河桥北 05:05
  (not dushiquan 05:30) and 安河桥北 往天宫院 04:58 (not dushiquan
  05:00); 人民大学 往安河桥北 05:40 / 往天宫院 05:13, 国家图书馆
  05:35/05:17, 西直门 05:29/05:22 (Wikipedia). FLAG: other dushiquan
  Line 4 firsts are unreliable — 往安河桥北 firsts in the south
  (天宫院–新宫） are ~25 min late (built on the wrong 05:30 departure)
  and ~4 min late in the north/centre (depot train vs through-train);
  往天宫院 firsts are ~2–3 min late (wrong 05:00 departure). Dushiquan's
  own table is internally inconsistent (天宫院 dep 05:30 but 安河桥北
  arrival 06:00 implies a 05:05 departure).
- **5** (23/23): dushiquan; 天通苑/立水桥 from Wikipedia (replaces
  wayschina lasts, ~5 min early: 天通苑 往天通苑北 23:59, 立水桥 23:54).
  Bendibao Line 5 is 1–2 min earlier than Wikipedia throughout.
- **6** (35/36; 红庙 omitted): dushiquan; 二里沟 (05:36/23:50,
  05:31/22:49) and 通运门 (05:01/22:59, 05:30/23:40) from Wikipedia +
  ivjn Line 6 operator table. App terminus is 潞城 but the line now runs
  to 潞阳; 往潞阳 full-train values are mapped to dir 潞城. Depot-start
  firsts kept as-is (e.g. 慈寿寺往金安桥 05:43, 草房往潞城 05:22).
- **7** (29/29): eastbound lasts + all firsts dushiquan (match ivjn full
  lasts within 0–1 min). Westbound (往北京西站） lasts REPLACED by ivjn
  Line 7 (2026-10-28 operator query) — dushiquan's whole westbound last
  column is ~30 min early, anchored to the OLD 环球度假区 last departure
  22:29. The last train from 环球度假区 is 22:59 (Wikipedia 环球度假区站,
  ivjn, gzhphb dt_31, Railbox — 4 sources vs dushiquan's 22:29), a FULL
  train to 北京西站， so every intermediate westbound last shifts ~30 min
  later (e.g. 湾子 00:05, 菜市口 23:58, 双井 23:43, 高楼金 23:04).
  Eastbound short-turns to 高楼金 (23:14 from 北京西站） are not used.
- **8** (35/36; 安贞门 omitted): dushiquan; 大红门 from Wikipedia
  (05:37/23:47, 05:24/23:19; opened 2025-11-08). 中国美术馆 north-first
  05:26 is CORRECT (Wikipedia 中国美术馆站: 往朱辛庄 05:26/23:41,
  往瀛海 05:16/23:26 — exact match to dushiquan; the "sequence implies
  ~05:46" suspicion was wrong). Southbound depot-start firsts 04:39–04:58
  (回龙观东大街–奥林匹克公园） kept as-is.
- **9** (13/13): dushiquan.
- **10** (44/44, loop 内环/外环）: dushiquan (full-loop lasts). FLAG:
  Wikipedia short-turns run later (内环往成寿寺, 外环往车道沟 — e.g.
  团结湖 23:30 vs dushiquan full-loop 23:06; 长春桥 内环往巴沟 00:12 /
  内环往成寿寺 22:51; 大红门 内环往巴沟 23:32 / 外环往车道沟 23:17)
  but only a few stations have Wikipedia short-turn values, so the file
  uses dushiquan's complete table. 团结湖 外环 last 23:42 breaks
  monotonicity by 1 min (Wikipedia says 23:44).
- **11** (3/3): ivjn Line 11 + Railbox full weekday timetable (107
  trains) — 新首钢 往金安桥 05:28/22:18, 北辛安 05:31/22:21 and
  05:44/22:34, 金安桥 往新首钢 05:41/22:31. This REPLACES dushiquan /
  gzhphb / Wikipedia (05:58/21:56), which is an older timetable —
  Railbox's full departure list proves trains run at 05:28/05:38/05:48
  and up to 22:18. Dirs are the app termini 金安桥/新首钢 (模式口 is
  not in the app).
- **12** (19/19): Wikipedia station pages for all 19 (coherent in both
  directions with the order …北太平庄, 马甸桥, 安华桥, 安贞桥, 和平西桥,
  光熙门…). Wayschina DROPPED (termini 22:50 both ends vs official
  东坝北 22:30 / 四季青桥 23:25). 蓟门桥: 往四季青桥 05:32/23:05 from
  Railbox; 往东坝北 06:08/23:41 from the bendibao index (fits Wikipedia
  neighbours 大钟寺 06:06/23:39 → 蓟门桥 06:08/23:41 → 北太平庄
  06:11/23:44 exactly). Depot-entry firsts kept (三元桥往四季青桥 05:12,
  东坝西往东坝北 05:14, etc. — 东坝车辆段出入段线 connects at 东坝西）.
  安华桥 Line 8 keeps dushiquan (Wikipedia Line 8 lasts there are ~35 min
  early and break coherence — Wikipedia Line 8 suspect at that station).
- **13** (17/18; 龙泽西 omitted): dushiquan. Runtime calibration: first-
  train runtime ~55–60 min matches dushiquan lasts; wayschina (~69 min)
  rejected. Confirmed by Wikipedia at 大钟寺 and 光熙门 (exact matches).
  霍营 first 05:00 both dirs (回龙观 depot-start).
- **13X = 地铁18号线** (8/8; app's 8 of the real 11 — 上地软件园,
  东北旺, 龙泽西 not in app): Wikipedia for 7 stations; wayschina lasts
  are ~11 min late toward 马连洼 and 1–4 min late toward 天通苑东, so
  Wikipedia replaces wayschina wherever available. Depot-start firsts
  kept (霍营东 往马连洼 05:09 — confirmed by beijing.gov.cn 2025-12-28,
  小辛庄停车场出入线接入霍营东东咽喉； 天通苑 往马连洼 05:26,
  回龙观西大街 往马连洼 05:17, 回龙观东大街 往马连洼 05:11).
  Short-turn lasts to 霍营东 (马连洼 23:19, 回龙观西大街 23:33,
  回龙观东大街 23:38) not used.
- **14** (33/33): dushiquan; 望京 from Wikipedia (firsts 05:17/06:05)
  with 往善各庄 last from wayschina (23:57 — Wikipedia 23:15 rejected,
  inconsistent with neighbours 阜通 23:46 / 东湖渠 23:51) and 往张郭庄
  last Wikipedia 22:47. FLAG: dushiquan neighbours imply 望京 往张郭庄
  first ~05:01 and 往善各庄 first ~06:13, but Wikipedia gives 05:17/06:05
  — possibly 望京-start trains (a Line 14 storage track sits at the
  platform's north end).
- **15** (20/20): dushiquan; 望京 from Wikipedia (05:16/22:49,
  06:03/23:36 — matches dushiquan interpolation exactly). Bendibao
  Line 15 is internally scrambled; do not use as primary.
- **16** (30/30): bendibao xl_665 (coherent; matches Wikipedia at
  5 stations).
- **17** (20/20): ivjn operator timetable (full 20 stations). Dushiquan's
  Line 17 is STALE (7 southern stations only, pre-2025-12-27 mid-section
  opening: 嘉会湖 first 05:30 vs ivjn 05:19; southbound lasts ~47 min too
  early — old 十里河-terminus times).
- **19** (10/10): dushiquan (6 stations) + Wikipedia/bendibao for the 4
  late-opening stations: 北太平庄 (05:55/23:50, 05:31/23:11, Wikipedia),
  平安里 (05:49/23:44, 05:37/23:17, Wikipedia), 太平桥 (05:46/23:41,
  05:41/23:21, bendibao xl_670 — lasts match wayschina exactly),
  景风门 (05:39/23:34, 05:47/23:27, bendibao + gzhphb + wayschina).
  Bendibao Line 19 is WRONG for 北太平庄 (05:32/22:42, 05:19/23:19 vs
  Wikipedia 05:31/23:11, 05:55/23:50) and for 新宫 (05:32/23:12 vs
  correct 05:30/23:25) — use it ONLY for 太平桥/景风门 firsts. FLAG:
  景风门 往新宫 first 05:47 equals dushiquan 草桥 05:47 (0 min for the
  2.68 km leg); the bendibao table is internally coherent (牛街 05:43 →
  景风门 05:47 → 草桥 05:51) but dushiquan says 草桥 05:47 — a 4-min
  discrepancy on 草桥 往新宫 first, unresolved. The same 2-min tension
  affects 太平桥 往新宫 first 05:41 vs dushiquan 牛街 05:41.
- **AP** (5/5): dushiquan. 3号航站楼 both dirs 06:20/22:50 (same loop train).
- **CP** (20/20): dushiquan; 朱房北 from Wikipedia (05:35/23:36,
  05:19/23:35 — replaces wayschina lasts 23:14/23:00, ~22–35 min early);
  蓟门桥 往昌平西山口 05:21/23:21 and 昌平西山口 往蓟门桥 05:00/22:51
  from beijing.gov.cn (official). Wayschina CP lasts are stale — do not
  use. FLAG: 清河站 往昌平西山口 first 05:21 and 生命科学园 north-first
  05:29 are depot-start outliers vs the through-train sequence (朱房北
  05:35 → 清河站 ~05:37); kept as sourced.
- **DAX** (3/3): firsts dushiquan (06:00 both ends); lasts wayschina
  (大兴机场 往草桥 23:00, confirmed by gzhphb + bendibao index).
  草桥往草桥 22:49 in dushiquan is an arrival → null.
- **FS** (24/24, combined 房山线+燕房线）: dushiquan FS (114) + FS_YANFANG
  (117) merged into dirs 燕山/东管头南 (房山-section 往燕山 = FS
  往阎村东 values; 阎村东 往燕山 05:05/22:30 from YANFANG, 往东管头南
  05:03/22:19 from FS; 燕山 terminus 往东管头南 05:30/22:55; 东管头南
  terminus 往燕山 05:47/23:14). 良乡大学城 (06:22/23:49, 05:07/22:30)
  and 阎村 (05:09/22:34, 05:46/23:11) from Wikipedia.
- **S1** (7/7): dushiquan. 上岸 not in app — not emitted.
- **T1** (13/16; 经海路/同济南路/荣京东街 omitted — YZ only): dushiquan
  (13 stations, plain app names). Gzhphb T1 times are for the full
  老观里–定海园 line, not the app's 13 stations.
- **XJ** (5/5): dushiquan; 植物园 renamed to 国家植物园； 万安 dropped
  (not in stations.json / not in app XJ routes).
- **YZ** (14/14): dushiquan; confirmed by Wikipedia 经海路站 (exact
  match). Wayschina YZ is inconsistent (columns/values ~40 min off) —
  ignored. ivjn YZ is 1 min earlier — ignored.

## Gaps (unresolved — values are null in bj.json)

- **文华路 / 13X 往天通苑东 first**: MISSING. Wikipedia 文华路站 shows
  no times; Railbox's `direction` parameter is ignored (both directions
  return the 往马连洼 timetable); no Moovit/bendibao per-station value
  found. Neighbour interpolation (NOT emitted) would be ~05:55
  (回龙观西大街 05:53 → 文华路 → 回龙观东大街 05:58). The last
  (23:08) is from wayschina — the only source; wayschina eastbound lasts
  run 1–4 min late on 13X, so the true last is likely ~23:05.
- **红庙, 龙泽西**: no entry at all (no service on their app line — see
  above). No further fetch will fix these unless the app's routes change.
- **潞阳**: no entry (no line in `routes.json`).

## Working files (not part of the deliverable)

- `/tmp/bj_data.py` — transcribed data (`DATA[line][station] =
  {dir: (first, last)}`, `None` = direction does not run) plus
  `OVERRIDE[line][station][dir] = (first, last)` (a `None` inside a tuple
  = keep DATA value for first / unknown for last). All tiebreak decisions
  are recorded inline as comments.
- `/tmp/build_bj.py` — build script (reads routes.json + stations.json +
  bj_data.py; applies the FS merge, the XJ rename, the terminus-null rule,
  and drops non-routes lines/stations and the six app-vs-reality pairs;
  validates and prints the coverage report).

## Addendum 2026-11-29 — Line 6 east terminus 潞城 → 潞阳

The Line 6 southern extension （潞城—潞阳） opened 2025-12-27; 潞阳 is the
current east terminus. `routes.json` / `routes_geo.json` / `stations.json`
already carry 潞阳 as the last Line 6 station (Beijing 421 includes it),
but `bj.json` still named the eastbound direction 潞城 (35 entries) and had
no 潞阳 entry — so Siri and the web timetable page said 「往潞城方向」.

Fix applied 2026-11-29 (local, metro-ios-native): all 35 Line 6
`"dir": "潞城"` renamed to `"dir": "潞阳"` (times unchanged — eastbound
departures at existing stations are unaffected by the one-stop extension);
潞阳 added with both directions `first: null, last: null` (westbound times
unsourced — gap; eastbound is the outward terminus direction). 潞城's
eastbound entry is now `{dir: 潞阳， null, null}`: the direction runs but
its first/last from 潞城 are unsourced, so Siri/web skip it rather than
invent times. Westbound first/last times at 潞城 and westward were sourced
pre-extension (trains originated at 潞城） and may have shifted now that
trains originate at 潞阳 — NOT re-verified; needs a post-2025-12-27 source
（北京地铁官网 / dushiquan Line 6 page re-read) for: 潞阳 westbound
first/last, 潞城 eastbound first/last, and confirmation of Line 6
westbound times network-wide. bj.json now 416 stations.

Follow-up 2026-11-29 (same day): 潞阳 westbound and 潞城 eastbound
first/last filled from the operator's station pages (bjsubway.com,
checked 2026-11-29; 潞阳 page:
`https://www.bjsubway.com/mobile/station/detail.html?loc=150996559`):
潞阳往金安桥 first 05:29, full-train last 22:44 (short-turn to
海淀五路居 last 23:24 NOT used — full-train-only rule); 潞城往潞阳
first 05:22, full-train last 23:51. 潞阳 eastbound stays null/null
(terminus arrivals → null, cf. 苹果园/金安桥）. Cross-check: 潞城
westbound existing 04:51/22:48 vs official 04:49/22:48 (+short-turn
23:28) — last matches the full-train value exactly; first differs by
2 min, left as-is pending the network-wide westbound re-verification
above. Firsts at both stations are depot-start values (non-monotonic
vs neighbours, same pattern as 慈寿寺/草房 — kept as sourced).

## Addendum 2026-12-16 — official bjsubway first/last audit & fix

User: many timetables wrong, fix against
https://www.bjsubway.com/station/smcsj/ . That page loads
`/api/guanwang/v2/getTimeinfos` (found in its inline JS);
downloaded the full JSON (27 lines, 2026-12-16) and compared
every (station, line, direction) first + full-train last
against `bj.json`, preserving app semantics: non-loop last =
last FULL train to the named terminus (official 分段/区间
half lasts not used); Line 2 last = full-loop; Line 10 last =
last to 巴沟 (内环) / 车道沟 (外环) as before; terminus
outward direction stays null/null (official arrival times
there are not departures); FS 往燕山 last kept (official
房山线 table ends at 阎村东, through-train 燕山 lasts are
not in it — firsts verified equal).

Result: **325 direction entries changed** (6号线 63, 10号线
46, 15号线 37, 2号线 32, 7号线 31, 13号线 24, 亦庄线 19,
9号线 16, 5号线 14, 1号线 12, 西郊线 12, 19号线 7, 8号线
3, 大兴机场线 3, 房山线 2, 昌平线 2, 首都机场线 2; mostly
1–3 min, some large: 10号线内环首车 ~16 min earlier,
8号线育知路/平西府/回龙观东大街往朱辛庄首车 04:57/04:54/
04:51 not 06:09/06:06/06:03, 大兴机场线草桥首车 05:30 not
06:00, 1号线苹果园 05:09/22:47 not 05:10/22:55).
3/4/11/12/13/14/16/17/18号线, S1, 燕房线 already matched
official exactly. Re-audit after fix: 0 diffs vs official
under the semantics above (except 阎村东 FS has no 往燕山
entry — covered by its 燕房线 entry 05:05/22:30).
Not in the official API, left as-is and still unverified:
亦庄T1 (incl. est entries 经海路/同济南路/荣京东街),
22号线 (construction), 安贞门 8号线 est entries (official
8号线 table omits 安贞门). 八角游乐园 official ——/——
(closed), no app entry, correct.

## 2026-12-16 mobile recheck (bjsubway.com/mobile/station/)
- Mobile station list/detail APIs (`allLine`, `getStationsByLineId`,
  `getStationDetail`) fetched for all 28 lines / 423 stations.
  Full (non-half) first/last match bj.json after the desktop
  getTimeinfos fix, except loop half-train lasts and terminus
  arrival times (app keeps terminus direction null).
- Added `shortDir`/`shortLast` to 259 direction entries where the
  mobile half-train last is later than the full-train last
  (1:54, 2:34, 4:23, 6:55, 7:27, 10:25, 13:17, 15:8, 18:7, CP:9),
  so the interval last is shown instead of appearing missing.
- Full-day posters: mobile `trainSchedules` lists the same 1439
  images / 19 lines as the 2026-12-01 harvest; bj-full.json still
  has OCR gaps and terminus mislabels under re-parse. Lines
  4/14/16/17/19/DAX/XJ/YF/T1 have no bjsubway posters.

## 2026-12-17 short-working (区间车) completion, all lines
User: Line 6 short workings missing entirely. Cause: table-style
poster legends were never sampled for several families, pale discs
（霍营 beige, 沙河高教园 purple, 海淀五路居 purple-grey) failed the
saturation gate, and origin-ring colours shadowed terminus colours
（回龙观 yellow). Visually verified every (line, direction, day)
legend on the official posters (1439 images, bjsubway
trainSchedules, harvested 2026-12-01 in ~/workspace/bj-timetable-harvest),
added manual colour->terminus entries in repair/merge2.py, re-ran
merge, and applied shorts-only (sw/se/tw/te/lg) into bj-full.json;
departure minutes w/e untouched, marks not in the table dropped
(1号线 weekend 72, 15号线 7). Do NOT re-run convert_bj_full.py.
- 6: 1629->2057 marks. Westbound was 0: 朝阳门 107 + 车公庄西 56 +
  海淀五路居 49 weekday, 海淀五路居 13 weekend. Eastbound added
  通州北关 141 weekday, 草房 weekend 111->173 (yellow discs).
- 13: 168->257 （东直门方向霍营 34w/8e, 西直门方向回龙观 weekend 47).
- 15: 156->773 （清华东路西口方向大屯路东 576 weekday,
  俸伯方向马泉营 156->197). Weekend 马泉营 hollow-ring discs are
  not detected by the reparse — still blank, not invented.
- CP: 716->1381 （昌平西山口方向沙河高教园 665 weekday).
- FS: 0->102 （燕山方向苏庄 102 weekday; weekend none on posters).
- 7: weekend 双合 +36, 高楼金 -48 relabelled (legend colours swap
  by day). 1: weekend 果园 +21, 四惠东 -12, 土桥 -4 (candidate
  re-derivation). 10: 内环巴沟 -44 (candidate re-derivation).
- No short workings on official posters: 3/5/9/11/12/AP/S1/YZ
  (legends show origin/through only), 18 already complete.
- No bjsubway posters: 4/14 (existing marks kept), 16/17 (no marks,
  no shortDir in bj.json either), 19/DAX/XJ/YF/T1/22 (not in
  bj-full). Left blank, not invented.
- Known residual gaps: 草房 westbound 23:21 海淀五路居 disc missed
  by reparse; 15 weekend 马泉营 ring discs undetected.

## 2026-12-17 Line 4/14 short workings from MTR Beijing posters
Source: mtr.bj.cn line pages line-4 / line-14, 68 stations,
264 timetable JPGs (weekday/weekend x 2 directions, terminus
stations 2 each), downloaded with station-page Referer into
~/workspace/bj-timetable-harvest/mtr414/ (images, extracted.json,
parse/extract/merge scripts). Minutes OCR'd with digit templates
built from visually read rows; discs matched to nearest minute;
direction by header name colour (4: blue=天宫院 red=安河桥北;
14: blue=张郭庄 red=善各庄), weekend by yellow header text.
Poster minutes replaced w/e (after-midnight kept as small
minutes; old small-minute trains not on posters kept).
- 4: minutes +484/-6 (peak blocks missing at 平安里/西直门/
  西苑 etc), marks 3738->3783 (+162/-117, 0 relabelled).
  Deleted old marks were mostly extra 黄村西大街 morning marks
  not on posters; 20 final-train 公益西桥 marks kept where the
  poster disc was not detected but bj.json shortLast agrees.
  Disc colours: yellow=黄村西大街 (天宫院 dir) / 中关村
  (安河桥北 dir, weekday only), green=新宫, purple=公益西桥
  (weekend interval is 公益西桥 only).
- 14: minutes +6/-6 (1-min corrections), marks 1158->1471
  (+313 weekday, 0 deleted/relabelled). Weekend posters have
  no interval discs; 善各庄 direction none either. Yellow=
  大瓦窑, green=丽泽商务区.
- Grey-disc bug: lg legend lists were incomplete (e.g.
  安河桥北 only 公益西桥 purple), so 黄村西大街/新宫 marks
  fell back to grey in the app. lg rebuilt complete for every
  4/14 direction from marks present, colours #FED255 yellow /
  #92D151 green / #C8BEF3 purple (poster legend medians).
- 14 shortDir/shortLast NOT added to bj.json: interval lasts
  (大瓦窑 ~20:14-21:28 by station, 丽泽商务区 earlier) are
  all before the full-train last (22:42+), and shortLast
  semantics elsewhere is an interval last later than the full
  last. Interval trains are in the full-day marks.
- Residual: 角门西 weekday 天宫院 poster itself prints
  10:59 10:54 10:59 (likely 10:49 typo); kept as printed,
  deduped. 东湖渠 weekday 张郭庄 poster has a stray green
  dot at 4:59 row with no minute; dropped. Duplicate-minute
  trains on posters （中关村 8:00/8:04... interval+full same
  minute) deduped to one minute with the interval mark.
  Backup: mtr414/bj-full-before-mtr414.json. Local only,
  not pushed/compiled.

## 2026-12-17 燕房线全天表 (bjmoa.cn)

- Source: 北京市轨道交通运营管理有限公司
  https://www.bjmoa.cn/trainTimeList_363.html?sline=24
  (user-supplied). 9 stations, 32 poster images
  (weekday/weekend x direction; termini single direction).
  Harvest + parsers: ~/workspace/bj-timetable-harvest/yanfang/
  (manifest-yf.json, parse_yf.py jpg template match,
  parse_png.py png template match, yf-assembled.json).
- Added `YF` to bj-full.json for all 9 stations:
  weekday 143 departures/direction, weekend 131
  (阎村东 weekend 130, see below), +4383 departures total.
  No interval trains: posters print plain minutes, no
  coloured discs/legend, so no sw/se/tw/te/lg marks.
- Validation: every weekday first/last matches bj.json
  exactly (16 direction entries); all lists monotonic, no
  duplicates; adjacent-station offsets 2-6 min throughout.
  bj.json unchanged.
- Residual inconsistency in official posters: 阎村东
  weekend to 燕山 last is 22:19 (130 trains) while 紫草坞
  weekend to 燕山 last is 22:32, implying a 22:30 departure
  from 阎村东 that its own poster does not print. Kept as
  printed per station, not fabricated.
- Same bjmoa timetable section also covers 大兴机场线 and
  19号线 (tabs on the page); not harvested yet.
  Local only, not pushed/compiled.

## 2026-12-17 大兴机场线+19号线全天表 (bjmoa.cn)

- Source: 北京市轨道交通运营管理有限公司 timetable tabs
  https://www.bjmoa.cn/trainTimeList_363.html?sline=26
  （大兴机场线） and ?sline=16 (19号线）, same section as
  燕房线 sline=24. Posters: 大兴机场线 3 stations, 8 images
  （星期一至星期五及重点保障时期 / 星期六和星期日 x
  direction; termini single direction); 19号线 10 stations,
  36 images （工作日/双休日 x direction). Harvest + parser:
  ~/workspace/bj-timetable-harvest/bjmoa-dax19/
  (manifest-dax.json, manifest-l19.json, parse.py navy-glyph
  template match seeded from hand-read 草桥/新发地 weekday
  posters, assemble.py, assembled.json; backup
  bj-full-before-dax19.json).
- Added `DAX` (3 stations, +938 departures: weekday
  124-125/direction, weekend 109-110) and `19` (10 stations,
  +5882 departures: weekday 193-197/direction, weekend
  130-131) to bj-full.json. No interval marks: posters print
  plain minutes, no coloured discs/legend, so no
  sw/se/tw/te/lg. (19号线 weekday 牡丹园方向 has 4 more
  trains from 新发地 than from 新宫， and 大兴机场线
  草桥方向 大兴新城 has 1 fewer weekday/weekend train than
  大兴机场； posters do not annotate these, kept as printed.)
- Validation: every weekday first/last matches bj.json
  exactly (DAX 4 + 19号线 18 direction entries); weekend
  first/last identical to weekday on both lines; all lists
  monotonic, no duplicates; adjacent-station first/last
  offsets consistent (DAX 7/12 min, 19号线 1-4 min).
  bj.json unchanged. Local only, not pushed/compiled.

## 2026-12-17 full audit (all lines, local only)
Re-audited bj-full.json + bj.json line by line: coverage, short
marks, grey fallback, legend completeness, first/last vs table,
timetable entry presence. Fixes applied locally, not pushed:
- 51 unmarked interval last trains marked from bj.json
  shortDir/shortLast (official mobile API): 1四惠东18, 6海淀五路居11,
  13霍营8, 7高楼金7, 15马泉营4, 10成寿寺3. Legend completed
  (+18 entries); grey fallback now 0 of 25113 marks.
- 49 large gaps (>=45min, 06:00-22:00) verified against bjsubway
  posters: all true missing rows (whole hour rows dropped, e.g.
  军事博物馆 weekend even hours). +544 minutes from posters
  (1:294, 15:88, 9:57, S1:38, FS:28, 10:23, 6:10, 11:6).
  Only remaining >=45 gap: 16丰台南路→北安河 weekend 10:57-12:01
  (no 16 poster in harvest; left blank, not invented).
- Line 2 inner/outer ring were swapped in bj-full (bj.json and
  posters agree: 东四十条 inner first 05:15 to 朝阳门, outer 05:21
  to 东直门). Swapped back at all 18 stations; marks/legends moved
  with their tables （积水潭=outer, 西直门=inner).
- YF full-day table merged from bjmoa posters (9 stations,
  weekday 143/dir, weekend 131; 阎村东 weekend last 22:19 on
  poster vs bj.json 22:30, kept as printed, flagged).
- 19/DAX full-day tables merged from bjmoa during this audit by
  parallel work (19: 10 stations, DAX: 3). Still no full table:
  T1, XJ, 22 (construction), 安贞门 8号线； timetable entry exists
  for every line, fallback shows first/last + labelled estimates.
- First/last vs table remaining diffs are mostly semantics
  (loop full-loop last, interval last later than full last);
  small first-train diffs remain on 9/S1/FS/11/15 east section
  where poster first train is later than bj.json depot-start
  first — bj.json kept (official API), not overwritten.
- Follow-up same audit: gap-fill minutes' interval marks synced
  from posters (1果园/土桥/四惠, 15马泉营, 10车道沟), 崔各庄
  大屯路东 origin-disc mislabels removed, Line 2 weekday tail
  segments restored from posters (+52 min, 13 directions +
  复兴门 first train), convert_bj_full.py ring rule fixed
  (Line 2 next=outer, Line 10 next=inner).
- 2026-12-17 user link loc=150997523 rechecked live: it is
  安贞门 10号线 only (4 posters, already in bj-full: 内环 w288/e170,
  外环 w287/e181). Official Line 8 station list (35 stations,
  北土城→安华桥) still has no 安贞门, so no 8号线 poster exists;
  bj.json 8号线 est entries kept, nothing fabricated.
- 2026-12-17 correction (user: 8号线没有安贞门这站): 安贞门 is
  10号线 only; Line 8 runs 奥体中心→北土城→安华桥. Removed the
  erroneous 8号线 安贞门 everywhere: bj.json est first/last,
  routes.json station list + edges (direct 北土城-安华桥 edge
  added), finalize_routes.py, track-bj.json segments merged to
  北土城>安华桥, station-elevation lines, deferred-opening
  tables (TransferEngine.swift + template.html). routes_geo.json
  Line 8 chain had 安贞桥 inserted at the same spot — also removed.
  distances/bj.json has no 北土城|安华桥 pair; left blank, not
  fabricated. 10号线 安贞门 data untouched.

## 2026-12-17 6号线快车（通过不停车）标注

- Official posters DO carry express marks (merge2.py had skipped
  通过不停车 legends): hollow rings, weekday only, 373 marks.
  R red: eastbound 褡裢坡—北运河东 skip (5 trains), westbound
  北运河东—褡裢坡 skip (12); G green: 金台路—郝家府 skip
  both ways (1+1, 海淀五路居/潞城 through); C cyan westbound
  东夏园/郝家府/北运河东/常营/黄渠 skip (1, from 潞阳);
  P pink westbound 郝家府—金台路 skip （潞城—车公庄西， 1).
  Weekend: none.
- Extracted from all 143 posters by ring hue/shape
  (~/workspace/bj-timetable-harvest/line6-express.json +
  apply_line6_express.py); dashed dwell boxes （常营/通运门
  temporary stop) excluded. Stored as bj-full xw/xe
  {minute: pattern text} + xl legend; displayed as hollow
  ring + 快车 legend in the full-day timetable.
- Marks run origin→end of skip segment and include the
  skipped stations' passing times (as printed); no mark
  after the segment. Zero overlap with 区间车 marks.

## 2026-12-17 all-lines special marks （始发/快车/停靠）
Official poster legends audited per line (bjsubway 1439 posters,
MTR 4/14 + newly harvested 16/17 in mtr1617/, bjmoa YF/19/DAX).
Added to bj-full: ow/oe+ol origin marks （始发空车/列车始发站为…/
始发站-终点站 pairs; 1/6/7/8/9/12/13/15/FS), CP express xw
（列车在昌平西山口站、…、沙河高教园站通过不停车， 25),
6号线 dwell dw （常营/通运门预计停靠虚线框， 404). Legend text
verbatim official. Confirmed none beyond terminus: 2/3/5/10/11/
AP/S1/YZ (699-poster legend OCR), 4/14 terminus-only, 16/17 no
legend at all, YF/19/DAX plain minutes. Residuals: 18号线始发
legend exists (9 posters) but minutes not extracted; 13西直门→霍营
米色圈/FS阎村东→国家图书馆紫圈/15望京东绿圈 partial misses;
15 weekend 马泉营 hollow + 6草房23:21 still blank; DAX Sunday
23:00+ extension footnote not in weekend table. Fragments/scripts
in ~/workspace/bj-timetable-harvest/special-marks/. Local only.

## B63 首都机场线日型 / 亦庄T1真实14站 (2026-12-18)

- 首都机场线 (AP) 海报只有两套表：`w` = 周五，`e` = 周一至周四+双休日
  （海报表头实证），不是通用的工作日/双休日。选表、选班、缓存 key、
  分段/pill/下一班条标签都必须按 AP bucket 走（B62 主链 + B63 AP-1/2/3
  漏网修复）；改 AP 相关代码时勿把 bucket 改回通用 weekend 语义。
- 3号航站楼往2号航站楼槽无海报：与3号航站楼往北新桥同车同分钟复制
  （现 w90/e88 逐分钟相等），保留勿删；重解析/手修时两槽必须同步，
  质量门 GEN-1 有两槽相等断言。
- 2号航站楼往北新桥末班 23:10 两表已补（w90/e88，末班 1390）；
  三元桥两方向异常分钟 22:08 已删（海报目视 2026-12-18：
  周一至周四·双休日往机场 22 时行 10/22/34、周五往北新桥 09/22/35/48）。
- 亦庄T1 改真实 14 站：定海园-定海园西-经海一路-亦创会展中心-荣昌东街-
  亦庄同仁-鹿圈东-泰河路-九号村-四海庄-太和桥北-瑞合庄-融兴街-屈庄。
  经海路/同济南路/荣京东街不是 T1 站（仅亦庄线）；九号村为运营站，
  不再标暂缓开通；老观里维持不显示（deferred 条目保留，map-line.svg
  源图已绘老观里一事待真机确认渲染源，勿擅自改源图）。
- 九号村首末班为泰河路/四海庄间按站距内插的估算（往定海园
  06:20/22:20、往屈庄 06:34/22:34，bj.json `est:true`），非官方；
  latlng [39.7537972, 116.502756] 为中文维基公开坐标（博兴路与泰河二街口，
  非运营方官方；与 OSM 轨道折线距离 2.4m、到泰河/四海端点 607m/991m
  与公开站距吻合）。T1 其余 12 站 latlng 仍缺失（批3，待 OSM stop 节点
  提取；禁止拿 track 段端点冒充站坐标）。
- 禁止重跑 convert_bj_full.py / gen_stations.py / gen_routes.py /
  finalize_routes.py 覆盖定点修复（convert 已加防覆盖断言；finalize
  的 LINES 与 routes.json 其他线路已漂移，重跑前须逐线对齐）。

## 22号线 (C65, 2026-12-23)

- Sources: user photo 首末班车时间表 (first/last; pink = 作者推测：
  甘露园/运河商务区/芙蓉西路/北运河东/齐心庄/马昌营） + docx
  《北京地铁22号线全线各站站台分时段列车时刻表-v3》（推算版，
  工作日/双休日逐分钟，蓝色=小交路红庙—潞源东）.
- `bj.json` "22": 20 stations, dirs 红庙/平谷， shortDir 潞源东
  where published; pink stations carry `"est": 1` (dir-level:
  运河商务区/芙蓉西路/北运河东 eastbound lasts are black in the
  photo but share the row's 预估 label).
- `bj-full.json` "22": 37 directions (docx has no 潞源东往平谷
  grid; its first 05:59 is in bj.json, last stays null), every
  grid `"est": 1` — derived minutes, app labels 预估 everywhere
  (full-day grid, next trains, route anchoring).
- Regenerate: `parse_line22_docx.py <docx> sections.json` then
  `gen_line22.py sections.json` (cross-checks docx headers and
  grid endpoints against the photo table; asserts on mismatch).
- Opening unified 2026-12-26: before that, timetable shows only
  with 建设图检索 on (main app); Siri/widget from 2026-12-26.
- Source anomalies kept verbatim: 北运河东往红庙末班 22:38
  (neighbours 芙蓉西路 22:51 / 潞源 22:46 — out of sequence in
  both photo and docx); 燕郊 both-direction last 22:36.
