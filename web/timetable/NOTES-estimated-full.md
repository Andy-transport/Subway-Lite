# Estimated full-day timetables — all cities (B34, 2026-12-17)

User direction 2026-12-17: 「咱们也推算整体补齐」「47城市都补齐」
「香港澳门公开时刻表用」. Beijing keeps its harvested official
full-day table (bj-full.json). Every other city (47) plus Beijing
lines without an official table （亦庄T1 / 西郊线 / 22号线） now
shows a full-day minute grid **derived in code**
(`TransferEngine.estimatedDayTable`, app/NativeTabData.swift) and
labelled 预估/估算 in the UI (`tt.estTableNote` /
`tt.estTableNote.public`). No `<city>-full.json` files were
created — derived minutes are never stored or presented as
official departures.

## Derivation

- Anchor: per-station first/last already in `web/timetable/<city>.json`.
  Missing station values (e.g. 佛山/温州/厦门 only termini
  published, 澳门 intermediate stations absent) are interpolated
  along the line's station order from known anchors (slope fit,
  ~2 min/stop fallback), marked estimated.
- Headways:
  - Shanghai: official period headways (`sh-headway.json`,
    service.shmetro.com, transcribed 2026-12-01).
  - Hong Kong: MTR published Average Train Frequency table
    (mtr.com.hk Service Hours, read 2026-12-17; ranges
    midpointed, early/late capped at 12 min). Airport Express
    flat 10 min per the same table.
  - Macau: MLM published intervals （氹仔线约 5–10.5 分，
    石排灣/橫琴约 6 分； Fri–Sun/public-holiday last 23:59,
    read 2026-12-17). Weekend table uses the 23:59 last.
  - Wuxi S1: public headways (weekday peak ~10, off-peak ~15,
    weekend peak ~12); termini first/last added to wx.json
    （江阴外滩→堰桥 06:25/21:36, 堰桥→江阴外滩 06:23/22:03,
    public sources read 2026-12-17).
  - Urumqi APM: one published direction added to wlmq.json
    （国际机场北→国际机场 07:52/00:20, public station page
    read 2026-12-17); reverse derived by mirroring, estimated.
  - Beijing 亦庄T1: 15 min （图定间隔， user口径， ±10 min);
    西郊线 ~12, 大兴机场线 ~11, 首都机场线 ~10 (assumed).
  - Elsewhere: generic period model by city size (peak /
    off-peak / early-late / weekend assumed intervals),
    labelled 假定发车间隔 in the UI note.
- Weekend tables reuse the standard-day first/last (except
  Macau above) with weekend headways — estimates, labelled.
- Next-train estimates use the same headway model, labelled
  预估; Beijing official-table directions stay unlabelled real.

## Coverage check (2026-12-17)

48 cities / 360 lines in routes data: every line has at least
one first/last anchor after the wx S1 / wlmq APM additions,
except Shanghai branch keys 5B/10B/11B whose timetable lives
under the parent line keys 5/10/11 (covered there; no duplicate
branch block is shown).
