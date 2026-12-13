# 澳门轻轨（city key `mo`）数据说明

来源：`~/workspace/macau-city/research.json` + `SOURCES.md`（2026-12-08 调研）。
3 线 15 站：氹仔線 TPL 13 站（媽閣—氹仔碼頭）、石排灣線 SPV 2 站
（協和醫院—石排灣）、橫琴線 HQL 2 站（蓮花—橫琴）。TPL/SPV/HQL 为
App 内部线键，非官方线号。站名用繁体（同香港先例）。

## 缺失 / 待复核（未编造）

- 线路颜色 97CA3A / 8966C3 / B82A3C 为二手色值（Wikivoyage 模板），
  官网未公布 HEX，待以官网线路图取色复核。
- 逐站首末班缺失：`web/timetable/mo.json` 只给各线两端站，
  取全线服务时间 06:30–23:15（周一至四）；周五至日及公众假期
  末班延至 23:59，现有表结构无法表达，未写入。两端站时刻是
  服务时间近似，非逐站官方首末班，待复核。
- 车站经纬度缺失：`web/latlng/latlng-mo.json` 为空对象 `{}`；
  `stations.json` 的 x/y 与 `map.svg` 均为示意排布，非真实坐标。
- 官方 logo：`logo.b64` 为澳门轻轨标志（Wikimedia Commons
  `Metro Ligeiro de Macau logo.svg`，源自 mlm.com.mo，PD-textlogo）。
  无官方出行 App 图标/商店 ID，transit 图标留空、
  商店跳转走默认。
- 票价为澳门币 MOP 按站数计价，数字票价不显示（同香港 return
  null/nil），规则文本在 `web/fare-info.json` 的 `mo` 项。
