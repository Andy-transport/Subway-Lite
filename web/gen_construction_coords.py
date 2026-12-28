#!/usr/bin/env python3
"""Pack harvested construction-line station coordinates for the
48城建设地图 (RealMapView planOverlay).

Source: per-city harvest files (default
~/workspace/proactivity/construction-coords/<city>.json, 37 cities,
2026-12-20). Formats vary by harvest batch:
  - dict with "lines" (most) or "projects" (bj)
  - top-level list of line objects (gz/hf/hk/nb/sh/sz/tj/wlmq/wx/xm)
  - station name under "name" or "station"; longitude under
    "lon" or "lng" (bj and the anchors batch carry both)
Coordinates are WGS-84 (OSM station/construction features,
Wikidata P625, or the existing latlng interchange tables);
stations with no real source are ESTIMATED (user
2026-12-20 「缺坐标就估计」): same-name operating-station
coords from web/latlng/latlng-<city>.json anchor first
(real, unflagged); interior gaps interpolate linearly by
station index between real anchors; ends extrapolate along
the nearest anchor pair (step capped); a line with one
anchor extends away from the city centroid; a line with
none seeds at the centroid. Estimated tuples carry a 4th
element 1 so the app labels them 估算 — never present an
estimated point as a real coordinate.

Output: web/construction-coords/construction-<city>.json, one
compact file per city (loaded per city, like web/track/):
  {"city": "sy", "lines": [{"line": "6号线一期",
    "segment": "鸭绿江北街—沙柳路",
    "stations": [["鸭绿江北街", null, null],
                 ["北塔", 41.831067, 123.449327], ...]}]}
Station tuples are [name, lat, lon] or [name, lat, lon, 1]
(1 = estimated), coords rounded to 6 dp.
"anchors" (existing-station endpoints recorded beside the
station list) are NOT packed: their position in the order is
not recorded (some sit at the head, some at the tail), so
connecting them could draw a wrong segment.

Exclusions (already drawn / standing removal — packing them
would double-draw or resurrect a removed line):
  - bj 22号线: drawn from BjPlanData.geoCoords already.
  - bj 京雄快线: packed since user 2026-12-20 「京雄也画」
    (昝岗 branch station dropped from main-line order).
  - bj 大兴机场线北延 （草桥—丽泽商务区）: packed since
    user 2026-12-20 「为什么建设地图大兴机场没到丽泽」 —
    建设地图 only (packed lines never draw on the ordinary
    map / 建设图 / 12月线网图); operating DAX stays
    草桥—大兴机场 (26C31 丽泽只去大兴机场线 unchanged
    outside the 建设地图).
Stations flagged approx in the harvest count as missing
and go through the same flagged estimation.

Usage: python3 web/gen_construction_coords.py [source-dir]
Prints per-city drawable segment counts (adjacent pairs with
both coordinates present and not identical).
"""
import json
import math
import os
import sys

SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/workspace/proactivity/construction-coords")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   "construction-coords")

# (city, line-name substring) pairs never packed, see docstring.
EXCLUDE = [("bj", "22号线"),
           # 13扩能剩余段已并入18号线改造拆分远期站序
           # (车公庄/西直门/四道口),避免同段双画
           ("bj", "13号线扩能提升工程"),
           # 单站恢复运营不是线路,不画不挂标识
           ("bj", "八角游乐园站恢复运营")]




# Beijing lines hand-completed 2026-12-20 (user: 20/19北延/
# 13拆/M101/1支线补齐 + 11二期/丽金线25, 平滑连接).
# Station order/names verified against official/环评/命名
# sources (see proactivity/next-batch-prep/batch-checklist.md);
# operating-station coords reuse web/latlng/latlng-bj.json so
# junctions meet the operating pins exactly; new-station
# coords with no public source are estimated from the
# official road-junction descriptions and flagged (4th=1).
# Junction stations shared by two lines carry identical
# tuples so the smoothed curves connect without a kink/gap.
# (line, segment, [(name, lat, lon, estimated?), ...])
BJ_OVERRIDES = [
    # Beijing tender: 亦庄火车站—台湖 (台湖车辆段加站).
    # The Taihu pin is a reference-map estimate.
    # 8号线东延至儿童医院 (user 2026-12-27 「8号线南延」;
    # 官方口径为东延: 首都之窗2026-10-26 十五五规划
    # 「深化8号线东延至儿童医院方案研究」, 具体走向/站点
    # 尚未最终确定、前期研究; 儿童医院新院区东侧预留
    # 8号线/S6地下接口). 用户定车站都标出来且并入既有
    # 8号线主线站序、不另开线路: 中间站龙湖天街为非官方
    # 估算站(公开猜测方案瀛海—龙湖天街—儿童医院),
    # 坐标取龙湖北京亦庄天街OSM位置并标估算; 儿童医院
    # 坐标按院区四至(博兴西路/四合路/新凤河路/东合盛街)
    # 估算标估算. PlanData beijingMerge 已 appendAfterAnchor
    # ("8"), 徽章/站序只认8号线.
    ("8号线东延(至儿童医院)", "瀛海—龙湖天街—儿童医院", [
        ("瀛海", 39.759432, 116.442751, 0),
        ("龙湖天街", 39.75183, 116.48705, 1),
        ("儿童医院", 39.738, 116.512, 1)]),
    ("亦庄线台湖车辆段加站", "亦庄火车站—台湖", [
        ("亦庄火车站", 39.8111, 116.595, 0),
        ("台湖", 39.82647, 116.60035, 1)]),
    # 大兴机场线北延: 丽泽商务区—草桥 (草桥 at
    # the operating DAX track endpoint, not the 10号线 pin). Drawn
    # only on the 建设地图 as a packed line in DAX colour
    # (operatingColorHex head match 大兴机场线）.
    ("大兴机场线北延", "丽泽商务区—草桥", [
        ("丽泽商务区", 39.86627, 116.32563, 0),
        ("草桥", 39.84613, 116.342482, 0)]),
    ("R4线一期北段(20号线一期)", "管庄路西口—燕京桥", [
        ("管庄路西口", 39.975923, 116.566123, 0),
        ("3号航站楼", 40.051757, 116.60985, 0),
        ("中德产业园", 40.05711, 116.63708, 1),
        ("临河", 40.08759, 116.65509, 1),
        # C49供图sense: 临河->燕京桥近南北向,燕京桥与
        # 临河同经度(估算),非继续向东北斜伸
        ("燕京桥", 40.11365, 116.65223, 1)]),
    # 3号线一期东段 / 12号线东延归属纠正 (user
    # 2026-12-21 13:45 「不应该是3连吗」): 东坝北—
    # 管庄路西口 is 3号线 (east section from 东坝北
    # excl. via 管庄路西口/楼梓庄桥西/楼梓庄/高辛庄
    # to 曹各庄北预留； 管庄路西口 = 3 + R4/20
    # interchange), NOT 12号线东延， which runs
    # 东坝北—东坝北街 only with 东坝北街 as its
    # terminus (北京市政府 2024-10-10 一体化规划
    # 公示 / 2025-12-19 东段开工 / 2026建设计划）.
    # The packed file previously carried 管庄路西口
    # on the 12号线 line and left 3号线 disconnected
    # from 东坝北； both lines are pinned here so a
    # re-pack cannot resurrect the wrong segment.
    # 东坝北 reuses latlng-bj, 管庄路西口 the
    # Wikipedia infobox coordinate (same tuple as
    # R4 above, so the interchange meets); the four
    # new 3号线 stations keep their previous
    # estimated tuples (flagged), 东坝北街 is
    # estimated ~1 km north of 东坝北 (北延 sense,
    # flagged — no public coordinate).
    ("3号线一期东段", "东坝北—曹各庄北", [
        ("东坝北", 39.974411, 116.549542, 0),
        ("管庄路西口", 39.975923, 116.566123, 0),
        ("楼梓庄桥西", 39.977507, 116.576042, 1),
        ("楼梓庄", 39.977486, 116.587525, 1),
        ("高辛庄", 39.979916, 116.601609, 1),
        # C49供图sense: 高辛庄向东后北弯西折,曹各庄北在
        # 高辛庄西北(估算),非东北
        ("曹各庄北", 39.991345, 116.595445, 1)]),
    ("12号线东延(剩余段)", "东坝北—东坝北街", [
        ("东坝北", 39.974411, 116.549542, 0),
        ("东坝北街", 39.98279, 116.56355, 1)]),
    ("19号线二期(北延)", "牡丹园—生命谷", [
        ("牡丹园", 39.974913, 116.363063, 0),
        ("北沙滩", 40.000124, 116.362043, 0),
        ("上清桥南", 40.01607, 116.35170, 1),
        ("清河小营桥", 40.03357, 116.337041, 0),
        ("西三旗", 40.05352, 116.32276, 1),
        ("龙泽西", 40.0713, 116.30178, 0),
        ("生命科学园南", 40.08465, 116.29836, 1),
        # C49供图sense: 终点在生命科学园西北(供图注科学
        # 谷,站名未改),非生命科学园南正北(估算)
        ("生命谷", 40.10168, 116.27160, 1)]),
    ("19号线二期(北延支线)", "上清桥南—清河站", [
        ("上清桥南", 40.01607, 116.35170, 1),
        ("清河站", 40.039864, 116.309172, 0)]),
    # 19南延: 新宫—海子角6新建站(北京市政府2026-10-30,
    # 三期批复/土建招标),坐标估算标估算
    ("19号线二期(南延)", "新宫—海子角", [
        ("新宫", 39.8111, 116.359, 0),
        ("新宫南", 39.80032, 116.37436, 1),
        ("西红门东", 39.78898, 116.35279, 1),
        ("新媒体产业基地", 39.76813, 116.34906, 1),
        ("观音寺", 39.74418, 116.34910, 1),
        ("磁各庄西", 39.72843, 116.34971, 1),
        # C49供图sense: 西红门东以南近南北向直下海子角,
        # 经度不再向东漂移(估算)
        ("海子角", 39.71446, 116.34973, 1)]),
    ("1号线支线", "青龙湖东—八角游乐园", [
        ("青龙湖东", 39.80694, 116.08694, 0),
        ("魏各庄", 39.80508, 116.10410, 1),
        ("王佐", 39.80886, 116.12549, 1),
        # C49供图sense: 青龙湖东-云岗近东西向,云岗以东
        # 才北弯后吕村(估算纬度压平)
        ("云岗", 39.80842, 116.15267, 1),
        ("后吕村", 39.830556, 116.165, 0),
        ("北宫", 39.84724, 116.16099, 1),
        ("张郭庄", 39.85675, 116.18099, 0),
        ("园博园西", 39.86872, 116.18667, 1),
        ("体育场南街", 39.89523, 116.19716, 1),
        ("八角游乐园", 39.90611, 116.20651, 1)]),
    # S6 user 2026-12-22: 走次渠换乘17号线,非嘉会湖;
    # 11站列示(9座口径冲突,站名以官方批复为准)
    ("S6线一期(新城联络线)", "3号航站楼—大兴新城", [
        ("3号航站楼", 40.051757, 116.60985, 0),
        ("徐辛庄", 40.001878, 116.640503, 1),
        ("宋庄艺术小镇", 39.951998, 116.671156, 1),
        ("北运河东", 39.902119, 116.701809, 0),
        ("花庄", 39.855366, 116.689106, 0),
        ("台湖演艺小镇", 39.823523, 116.646988, 1),
        ("次渠", 39.802509, 116.585682, 0),
        ("马驹桥", 39.777786, 116.543505, 1),
        ("开发区西区", 39.763893, 116.48214, 1),
        ("瀛海南", 39.75, 116.420774, 1),
        ("大兴新城", 39.736106, 116.359409, 0)]),
    # Reference-aligned estimated pins for the Beijing construction map.
    # 北运河东 keeps the operating true coordinate (user 2026-12-22:
    # M101与22换乘改北运河东), overriding the patch's 城市副中心站 pin.
    ("M101线一期", "商务园—张家湾东", [
        ("商务园", 39.945578, 116.644396, 1),
        ("通州西站", 39.938589, 116.645448, 1),
        ("通顺路", 39.928177, 116.652112, 1),
        ("通州会议中心", 39.930745, 116.668016, 1),
        ("龙旺庄", 39.928938, 116.679146, 1),
        ("通胡大街", 39.913938, 116.685064, 1),
        ("玉带河大街", 39.906021, 116.692968, 1),
        ("北运河东", 39.902119, 116.701809, 0),
        ("行政办公西区", 39.899389, 116.707972, 1),
        ("北京大剧院", 39.884032, 116.714883, 1),
        ("体育中心", 39.865917, 116.714446, 1),
        ("张家湾西", 39.856669, 116.709422, 1),
        ("张家湾", 39.850346, 116.723495, 1),
        ("张家湾东", 39.850370, 116.737973, 1)]),
    ("11号线二期", "新首钢—丽泽商务区", [
        ("新首钢", 39.908239, 116.158578, 0),
        ("型材", 39.90049, 116.16522, 1),
        ("锅炉厂南路", 39.89546, 116.17896, 1),
        ("衙门口西", 39.89523, 116.1879, 1),
        ("体育场南街", 39.89523, 116.19716, 1),
        ("衙门口东", 39.89544, 116.21200, 1),
        ("鲁谷大街", 39.89189, 116.22388, 1),
        ("吴家村", 39.888755, 116.234417, 1),
        ("小瓦窑", 39.888713, 116.246804, 1),
        ("青塔", 39.888714, 116.267846, 1),
        ("万丰路", 39.896458, 116.288464, 1),
        ("莲花桥", 39.896159, 116.304306, 0),
        ("北京西站", 39.893544, 116.314921, 0),
        ("马连道", 39.88062, 116.32033, 1),
        ("丽泽商务区", 39.86627, 116.32563, 0)]),
    # Station names per user-supplied 25号线三期(丽金线)线路示意图
    # (2026-12-27, based on 三期建设规划2022-2027二次环评, 2022-07):
    # 东管头南/东管头(换14)/丽泽商务区/南菜园/广安门/南礼士路(换1)/
    # 月坛桥/金融街/灵境胡同(换4). 东管头 takes the operating
    # 14号线 pin; 南菜园/月坛桥 keep the prior estimated pins
    # (鸭子坊街/金融街西 positions); 广安门 keeps the 广安门内 pin
    # position but is not the 7号线 station name (no transfer marked).
    ("25号线三期(丽金线)", "东管头南—灵境胡同", [
        ("东管头南", 39.853142, 116.316661, 0),
        ("东管头", 39.86616, 116.31469, 0),
        ("丽泽商务区", 39.86627, 116.32563, 0),
        ("南菜园", 39.87628, 116.35143, 1),
        ("广安门", 39.888568, 116.351727, 0),
        ("南礼士路", 39.905893, 116.346567, 0),
        ("月坛桥", 39.91225, 116.34915, 1),
        ("金融街", 39.912426, 116.355324, 1),
        ("灵境胡同", 39.91478, 116.367274, 0)]),
    ("13号线改造拆分（远期）", "马连洼—东直门", [
        ("马连洼", 40.03154, 116.265884, 0),
        ("上地软件园", 40.0426, 116.28057, 0),
        ("东北旺", 40.05192, 116.28875, 0),
        ("龙泽西", 40.0713, 116.30178, 0),
        ("龙泽", 40.069573, 116.313203, 0),  # operating 13 pin; was estimated 647m east
        ("回龙观", 40.069525, 116.329755, 0),
        ("霍营", 40.070441, 116.353942, 0),
        ("东小口", 40.062472, 116.378642, 0),
        ("立水桥", 40.051317, 116.405624, 0),
        ("北苑", 40.041663, 116.428187, 0),
        ("望京西", 39.994158, 116.441705, 0),
        ("芍药居", 39.975953, 116.429738, 0),
        ("光熙门", 39.966984, 116.425641, 0),
        ("柳芳", 39.956803, 116.426621, 0),
        ("东直门", 39.939886, 116.428104, 0)]),
    ("18号线改造拆分（远期）", "车公庄—天通苑东", [
        ("车公庄", 39.931155, 116.349343, 0),
        ("西直门", 39.939217, 116.349235, 0),
        ("四道口", 39.95944, 116.34028, 0),
        ("大钟寺", 39.965273, 116.339014, 0),
        ("知春路", 39.975093, 116.33439, 0),
        ("保福寺", 39.983797, 116.332317, 0),
        ("五道口", 39.991478, 116.331702, 0),
        ("清华东路西口", 39.99891, 116.33294, 0),
        ("上地", 40.031694, 116.313861, 0),
        ("清河站", 40.039864, 116.309172, 0),
        ("西二旗", 40.051716, 116.300181, 0),
        ("龙泽西", 40.0713, 116.30178, 0),
        ("回龙观西大街", 40.07755, 116.32545, 0),
        ("文华路", 40.07895, 116.33606, 0),
        ("回龙观东大街", 40.07961, 116.356823, 0),
        ("霍营东", 40.0806, 116.369533, 0),
        ("天通苑", 40.073775, 116.40664, 0),
        ("太平庄", 40.07272, 116.42057, 0),
        ("天通苑东", 40.06498, 116.43592, 0)]),
    # C49供图sense (user 10供图, 只取走向): 15二期俸伯
    # 向东近水平至南彩; 17支线天通苑东向北近南北向
    # 海鶄落/定泗路/北七家(原线性外推向东北斜伸,path
    # 为空)。新站坐标均为估算并标估算。
    ("15号线二期(东延)", "俸伯—南彩", [
        ("俸伯", 40.131379, 116.678978, 0),
        ("南彩", 40.13241, 116.71542, 1)]),
    ("17号线二期(支线)", "天通苑东—北七家", [
        ("天通苑东", 40.06498, 116.43592, 0),
        ("海鶄落", 40.10219, 116.42707, 1),
        ("定泗路", 40.11699, 116.42709, 1),
        ("北七家", 40.13179, 116.42218, 1)]),
]
# Beijing Line 28 construction map: approximate positions registered
# to the reference image and existing map stations; no new stops.
# 京雄快线 packed stations must match BjPlanData.geoCoords pins
# (2026-12-21 C54: harvested 雄州/金融岛/雄安城际 sat 265-570 m
# from the pins, line detached after C52 smoothing).
BJ_JINGXIONG_PINS = {
    "雄安": (39.054723, 116.155846),
    "雄州": (39.0114194, 116.0937278),
    "金融岛": (39.0104806, 115.9561483),
    "雄安城际": (39.0101881, 115.9356489),
}
# 28号线 All9 (v3-after-Line28-All9 final state,
# user定案 2026-12-22): all nine stations take the
# new packed coordinates and every one is flagged
# estimated (1) — including 东大桥/京广桥/大望路/
# 大郊亭, whose old harvested coords were unflagged.
BJ_CBD_ESTIMATES = {
    "东大桥": (39.92143, 116.4442),
    "京广桥": (39.9175, 116.45602),
    "光华路": (39.91204, 116.46338),
    "景辉街": (39.90889, 116.46335),
    "大望路": (39.90755, 116.47179),
    "茂兴西路": (39.90086, 116.47647),
    "大郊亭": (39.89292, 116.48107),
    "广渠路": (39.89199, 116.49741),
    "广渠东路": (39.88708, 116.50266),
}

# Harvest line names these overrides replace (old combined
# 19北延及支线 sequence, straight-line estimates, etc.).
BJ_OVERRIDE_REPLACES = {
    "亦庄线台湖车辆段加站",
    "大兴机场线北延",
    "R4线一期北段(20号线一期)",
    "3号线一期东段", "12号线东延(剩余段)",
    "19号线二期(北延及北延支线)",
    "1号线支线", "M101线一期", "S6线一期(新城联络线)", "11号线二期",
    "25号线三期(丽金线)",
    "15号线二期(东延)", "17号线二期(支线)",
}

# Shenyang lines hand-corrected 2026-12-20 (user supplied a
# geographic Shenyang network map, 「沈阳地铁走向参考」; only
# the alignment sense was used, no geometry traced/copied).
# The generic estimator had seeded 9号线二期 at the city
# centroid (no anchors: it drew west of 中街 instead of east
# of 建筑大学 along 浑南中路/规划沈抚二号路), extrapolated
# 6号线 north end as a straight line ~1.5 km west of the
# 鸭绿江北街 corridor it follows, and laid 10号线二期 east
# end flat along lat 41.65 instead of descending south-west
# from 张沙布 along 长青南街/创新路. Estimated stations are
# placed on the published road corridors (OSM road geometry,
# ODbL) and flagged; operating interchange coords reuse the
# harvest/latlng values so junctions meet the operating pins.
# 雪松路 is the 6/10 interchange: both lines carry the same
# tuple (迎春街 x 雪松路) so they meet.
SY_OVERRIDES = [
    ("6号线一期", "鸭绿江北街—沙柳路", [
        ("鸭绿江北街", 41.905, 123.463, 1),
        ("文储路", 41.892, 123.462, 1),
        ("观音路", 41.879, 123.461, 1),
        ("西窑", 41.866, 123.458, 1),
        ("金山北路", 41.855, 123.454, 1),
        ("英雄公园", 41.845, 123.451, 1),
        ("铁山路", 41.8385, 123.4508, 1),
        ("北塔", 41.831067, 123.449327, 0),
        ("沈阳大学", 41.816358, 123.450969, 0),
        ("中街", 41.798969, 123.454381, 0),
        ("大南门", 41.791347, 123.452459, 1),
        ("市妇婴医院", 41.783726, 123.450537, 1),
        ("大南边门", 41.776104, 123.448615, 1),
        # 南塔: operating 3号线 pin (latlng-sy), not the
        # harvest OSM point 857 m west, so the interchange
        # meets; westward turn to 市图书馆 follows.
        ("南塔", 41.765767, 123.456386, 0),
        ("自动化所机器人中心", 41.762024, 123.443253, 0),
        ("市图书馆", 41.757581, 123.429287, 0),
        ("三好桥", 41.751326, 123.418551, 1),
        ("南堤西路", 41.74507, 123.407814, 1),
        ("长白岛", 41.738815, 123.397078, 0),
        ("马总", 41.73458, 123.38547, 1),
        ("竞赛", 41.730346, 123.373863, 1),
        ("浑河站", 41.726111, 123.362255, 0),
        ("族兴路", 41.714932, 123.357203, 1),
        ("下河湾", 41.703752, 123.352151, 0),
        ("满融", 41.692572, 123.347099, 1),
        ("高楼子", 41.681393, 123.342047, 1),
        ("葵松路", 41.670214, 123.336995, 1),
        ("雪松路", 41.662, 123.334, 1),
        ("沙柳路", 41.650, 123.337, 1)]),
    ("9号线二期", "建筑大学—石庙子", [
        ("杨官", 41.754, 123.527, 1),
        ("祝科街", 41.7635, 123.5379, 1),
        ("王家湾", 41.7705, 123.548, 1),
        ("国公寨大街", 41.777, 123.565, 1),
        ("石庙子", 41.783, 123.585, 1)]),
    ("10号线二期", "张沙布—丁香街", [
        ("营城子", 41.698, 123.512, 1),
        ("孙家寨", 41.686, 123.505, 1),
        ("南岭", 41.676, 123.498, 1),
        ("沈本二街", 41.668, 123.488, 1),
        ("莫子山公园", 41.661, 123.475, 1),
        ("自动化所鲁美学院", 41.656, 123.464, 1),
        ("创新一路", 41.64876, 123.451809, 0),
        ("智慧大街", 41.647766, 123.440762, 1),
        ("白塔二南街", 41.646771, 123.429716, 1),
        ("东北大学浑南校区", 41.645777, 123.418669, 0),
        ("沈阳南站", 41.665887, 123.403403, 0),
        ("体育学院", 41.665643, 123.388289, 0),
        ("国际展览中心", 41.665399, 123.373175, 1),
        ("雪松路", 41.662, 123.334, 1),
        ("大格", 41.661, 123.320, 1)]),
]
SY_OVERRIDE_REPLACES = {"6号线一期", "9号线二期", "10号线二期"}

# Shijiazhuang Line 1 extensions (user 2026-12-21
# 石家庄1/3/4图建设供图不严格道路): the harvested
# tuples for both Line 1 sections were the same two
# east-side points, so 二期北段 and 三期 drew on top of
# each other near 北宋. Rebuilt from published
# alignments: 二期北段 福泽-东洋 3.1km along 新城大街
# north (东上泽/东洋 estimated, flagged); 三期
# 槐安西路-上庄-西王 3.77km along 上庄大街/中山西路
# (槐安西路 at 上庄大街x槐安路, 上庄 at 中山西路x兴华街,
# estimated, flagged). Operating termini carry latlng
# coords so the extensions meet the operating line.
# Construction paths for sjz are smooth station-to-
# station corridors, not strict road routing.
SJZ_OVERRIDES = [
    ("1号线二期北段", "福泽—东洋", [
        ("福泽", 38.15361, 114.61531, 0),
        ("东上泽", 38.167, 114.616, 1),
        ("东洋", 38.181, 114.617, 1)]),
    ("1号线三期", "槐安西路—西王", [
        ("槐安西路", 38.030, 114.372, 1),
        ("上庄", 38.039, 114.384, 1),
        ("西王", 38.03947, 114.40118, 0)]),
]
SJZ_OVERRIDE_REPLACES = {"1号线二期北段", "1号线三期"}


def lines_of(data):
    if isinstance(data, list):
        return data
    return data.get("lines") or data.get("projects") or []


def station_tuple(s):
    name = s.get("name") or s.get("station") or ""
    lat = s.get("lat")
    lon = s.get("lon", s.get("lng"))
    if s.get("approx") or lat is None or lon is None:
        return [name, None, None]
    return [name, round(float(lat), 6), round(float(lon), 6)]


def latlng_table(city):
    path = os.path.join(os.path.dirname(OUT), "latlng",
                        "latlng-%s.json" % city)
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


# City-centre seeds where the latlng table is empty
# (mo): estimation only, every point flagged.
CITY_SEED = {"mo": (22.1987, 113.5439)}


def estimate(stations, table, city=""):
    """Fill missing coords, flagging estimates with a 4th
    element 1. Real anchors: harvested coords, then
    same-name operating-station coords (unflagged)."""
    pts = []
    for name, lat, lon in stations:
        if lat is None and name in table:
            v = table[name]
            if isinstance(v, (list, tuple)) and len(v) >= 2:
                lat, lon = round(float(v[0]), 6), round(float(v[1]), 6)
        pts.append([name, lat, lon])
    anchors = [i for i, p in enumerate(pts) if p[1] is not None]
    if len(pts) < 2:
        if pts and pts[0][1] is None and table:
            vals = [v for v in table.values()
                    if isinstance(v, (list, tuple))
                    and len(v) >= 2]
            if vals:
                pts[0][1] = round(sum(float(v[0]) for v in vals)
                                  / len(vals), 6)
                pts[0][2] = round(sum(float(v[1]) for v in vals)
                                  / len(vals), 6)
                pts[0].append(1)
        return pts
    vals = [v for v in table.values()
            if isinstance(v, (list, tuple)) and len(v) >= 2]
    if vals:
        clat = sum(float(v[0]) for v in vals) / len(vals)
        clon = sum(float(v[1]) for v in vals) / len(vals)
    elif anchors:
        clat, clon = pts[anchors[0]][1], pts[anchors[0]][2]
    elif city in CITY_SEED:
        clat, clon = CITY_SEED[city]
    else:
        return pts  # no anchor, no city table: cannot place
    step_deg = 0.011  # ~1.2 km typical station spacing
    if not anchors:
        # Seed at centroid, gentle NE run, all estimated.
        for i, p in enumerate(pts):
            d = i - (len(pts) - 1) / 2
            p[1] = round(clat + d * step_deg * 0.5, 6)
            p[2] = round(clon + d * step_deg, 6)
            p.append(1)
        return pts
    if len(anchors) == 1:
        a = anchors[0]
        alat, alon = pts[a][1], pts[a][2]
        dx, dy = alon - clon, alat - clat
        norm = math.hypot(dx, dy) or 1.0
        ux, uy = dx / norm, dy / norm
        if norm < 1e-9:
            ux, uy = 1.0, 0.5
        for i, p in enumerate(pts):
            if p[1] is None:
                d = i - a
                p[1] = round(alat + uy * step_deg * d, 6)
                p[2] = round(alon + ux * step_deg * d, 6)
                p.append(1)
        return pts
    # Interior: linear by index between anchors.
    for lo, hi in zip(anchors, anchors[1:]):
        for i in range(lo + 1, hi):
            t = (i - lo) / (hi - lo)
            pts[i][1] = round(pts[lo][1] + (pts[hi][1] - pts[lo][1]) * t, 6)
            pts[i][2] = round(pts[lo][2] + (pts[hi][2] - pts[lo][2]) * t, 6)
            pts[i].append(1)
    # Ends: extrapolate nearest anchor-pair direction,
    # per-station step capped so a long gap cannot fling
    # the terminus across the city.
    def extrapolate(edge, near, far):
        gap = near - far  # signed: step per +1 station index
        dlat = (pts[near][1] - pts[far][1]) / gap
        dlon = (pts[near][2] - pts[far][2]) / gap
        norm = math.hypot(dlat, dlon)
        cap = 0.018
        if norm > cap:
            dlat, dlon = dlat * cap / norm, dlon * cap / norm
        elif norm < 1e-9:
            dlat, dlon = step_deg * 0.5, step_deg
        for i in edge:
            d = i - near
            pts[i][1] = round(pts[near][1] + dlat * d, 6)
            pts[i][2] = round(pts[near][2] + dlon * d, 6)
            pts[i].append(1)
    extrapolate(range(anchors[0] - 1, -1, -1),
                anchors[0], anchors[1])
    extrapolate(range(anchors[-1] + 1, len(pts)),
                anchors[-1], anchors[-2])
    return pts


def drawable(stations):
    n = 0
    for a, b in zip(stations, stations[1:]):
        if (a[1] is not None and b[1] is not None
                and (a[1], a[2]) != (b[1], b[2])):
            n += 1
    return n


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for fn in sorted(os.listdir(SRC)):
        if not fn.endswith(".json"):
            continue
        city = fn[:-5]
        with open(os.path.join(SRC, fn), encoding="utf-8") as f:
            src_lines = lines_of(json.load(f))
        lines = []
        for line in src_lines:
            name = line.get("line") or ""
            # 市郊铁路不进建设地图(用户2026-12-20)
            if "市郊铁路" in name:
                continue
            if any(c == city and sub in name
                   for c, sub in EXCLUDE):
                continue
            if city == "bj" and name in BJ_OVERRIDE_REPLACES:
                continue
            if city == "sy" and name in SY_OVERRIDE_REPLACES:
                continue
            if city == "sjz" and name in SJZ_OVERRIDE_REPLACES:
                continue
            raw = [station_tuple(s)
                   for s in line.get("stations") or []]
            if city == "bj" and "京雄快线" in name:
                raw = [[s[0], *BJ_JINGXIONG_PINS[s[0]]] + s[3:]
                       if s[0] in BJ_JINGXIONG_PINS else s
                       for s in raw if s[0] != "昝岗"]
            stations = estimate(raw, latlng_table(city), city)
            if city == "bj" and name == "28号线(CBD线)一期":
                # All9: replace all nine with the new
                # estimated coordinates (see above).
                stations = [
                    [s[0], *BJ_CBD_ESTIMATES[s[0]], 1]
                    if s[0] in BJ_CBD_ESTIMATES
                    else s for s in stations]
                # 金台夕照 is a 28号线 interchange on the
                # 建设地图 (user 2026-12-28 「切换到建设
                # 地图该站加28号线」, screenshot showed
                # only 10/22号线): insert after 京广桥
                # (its operating 10号线 pin, real coords
                # from latlng-bj, unflagged) so the
                # construction-face badge/ride interchange
                # derive from the packed sequence like
                # 东大桥's 28号线; ordinary/December faces
                # never load the packed line.
                if not any(s[0] == "金台夕照"
                           for s in stations):
                    at = next(
                        (i for i, s in enumerate(stations)
                         if s[0] == "京广桥"),
                        len(stations) - 1)
                    stations.insert(
                        at + 1,
                        ["金台夕照", 39.915959, 116.455525])
            if city == "bj" and name == "7号线三期(北延)":
                stations = [
                    ["航天桥", 39.922593, 116.304219, 1]
                    if s[0] == "航天桥" else s for s in stations]
            entry = {"line": name, "stations": stations}
            if line.get("segment"):
                entry = {"line": name,
                         "segment": line["segment"],
                         "stations": stations}
            lines.append(entry)
        if city == "sy":
            for nm, seg, sts in SY_OVERRIDES:
                lines.append({
                    "line": nm, "segment": seg,
                    "stations": [
                        [n, lat, lon, 1] if est
                        else [n, lat, lon]
                        for n, lat, lon, est in sts]})
        if city == "sjz":
            for nm, seg, sts in SJZ_OVERRIDES:
                lines.append({
                    "line": nm, "segment": seg,
                    "stations": [
                        [n, lat, lon, 1] if est
                        else [n, lat, lon]
                        for n, lat, lon, est in sts]})
        if city == "bj":
            # Hand-completed Beijing lines (BJ_OVERRIDES,
            # incl. 13/18改造拆分远期): explicit station
            # order + coords, estimated flagged.
            for nm, seg, sts in BJ_OVERRIDES:
                lines.append({
                    "line": nm, "segment": seg,
                    "stations": [
                        [n, lat, lon, 1] if est
                        else [n, lat, lon]
                        for n, lat, lon, est in sts]})
        out_path = os.path.join(
            OUT, "construction-%s.json" % city)
        # Preserve road-aligned paths written by
        # gen_construction_roads.py when the line and its
        # station tuples are unchanged, so re-packing
        # coordinates does not wipe the road alignment.
        # Keyed by (line, segment, stations): a city can
        # carry two segments under one line name (nb
        # 10号线（宁慈线） x2) — keying by line alone
        # dropped the first segment's path on re-pack
        # (found 2026-12-21 C47 re-pack, nb 4494->730B).
        try:
            with open(out_path, encoding="utf-8") as f:
                old = {(l.get("line"), l.get("segment"),
                        json.dumps(l.get("stations"))): l
                       for l in json.load(f).get("lines", [])}
        except (OSError, ValueError):
            old = {}
        for entry in lines:
            prev = old.get((entry["line"],
                            entry.get("segment"),
                            json.dumps(entry["stations"])))
            if prev and prev.get("path"):
                entry["path"] = prev["path"]
        packed = {"city": city, "lines": lines}
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(packed, f, ensure_ascii=False,
                      separators=(",", ":"))
            f.write("\n")
        segs = sum(drawable(l["stations"]) for l in lines)
        total += segs
        est = sum(1 for l in lines for st in l["stations"]
                  if len(st) > 3)
        print("%s lines=%d drawable-segments=%d "
              "estimated-stations=%d bytes=%d"
              % (city, len(lines), segs, est,
                 os.path.getsize(out_path)))
    print("TOTAL drawable-segments=%d" % total)


if __name__ == "__main__":
    main()
